#include <stdbool.h>
#include "bsp_board.h"
#include "gd32f527_usart.h"
#include "rtiostream.h"
#ifdef CMFOC3_KINCO
#include "gd32f527_dma.h"
#endif

#define UART_STREAM 0
#ifdef CMFOC3_SENSORLESS_MODEL
#include "cm31_config.h"
#define UART_BAUD CM31_BAUD
#else
#define UART_BAUD 115200U
#endif
#define RX_SIZE 2048U
#define TX_SIZE 4096U
#define UART_ERRORS (USART_STAT0_PERR | USART_STAT0_FERR | USART_STAT0_NERR | USART_STAT0_ORERR)

/* Kinco RX is written by DMA. Other targets use the USART interrupt for RX. */
static volatile uint8_t rx[RX_SIZE], tx[TX_SIZE];
static volatile size_t rx_head, rx_tail, tx_head, tx_tail;
static bool stream_open;
volatile uint32_t cmfoc3_uart_rx_errors;
volatile uint32_t cmfoc3_uart_rx_overflows;
volatile uint32_t cmfoc3_uart_tx_drain_timeouts;

#ifdef CMFOC3_SENSORLESS_MODEL
/* R2024b XCP on SxI uses a little-endian WORD length and counter, then a WORD
   checksum. Hold incoming data until the vendor stack can read the full CTO. */
#if XCP_SERIAL_HEADER_FORMAT != 4 || XCP_SERIAL_TAIL_FORMAT != 2
#error Unsupported CMFOC3 XCP serial frame format
#endif
#define SXI_HEADER_BYTES 4U
#define SXI_CHECKSUM_BYTES 2U
static size_t rx_frame_left, rx_observed_head, tx_frame_left;
static size_t tx_writer;
static bool tx_staging;
volatile uint32_t tx_packets, tx_staged, tx_bytes;
static uint32_t rx_progress_cycles;
volatile uint32_t cmfoc3_uart_rx_frame_errors;

#ifdef CMFOC3_KINCO
/* GD32F527 manual, table 14-2: USART2_RX = DMA0 channel 1, request 4.
   The ring is in ordinary SRAM. One completion interrupt per 2048 bytes
   accounts for full wraps, including when XCP takes a while to poll again. */
#define RX_DMA_FULL DMA_FLAG_ADD(DMA_INTF_FTFIF, DMA_CH1)
static volatile uint32_t rx_dma_wraps;
static uint32_t rx_dma_seen;
volatile uint32_t cmfoc3_uart_error_flags;
/* USART2_TX uses DMA0 channel 3, request 4. Its IRQ owns tx_tail and
   tx_dma_count; foreground publishes tx_head only after filling the ring. */
#define TX_DMA_FULL DMA_FLAG_ADD(DMA_INTF_FTFIF, DMA_CH3)
#define TX_DMA_ERRORS DMA_FLAG_ADD(DMA_INTF_TAEIF | DMA_INTF_SDEIF, DMA_CH3)
#define TX_DMA_CONTROL (DMA_PERIPH_4_SELECT | DMA_MEMORY_TO_PERIPH | DMA_CHXCTL_MNAGA | \
                        DMA_CHXCTL_FTFIE | DMA_CHXCTL_TAEIE | DMA_CHXCTL_SDEIE)
static volatile size_t tx_dma_count;
static volatile bool tx_dma_failed;

void DMA0_Channel3_IRQHandler(void)
{
    const uint32_t flags = DMA_INTF0(DMA0);
    if ((flags & TX_DMA_ERRORS) != 0U) {
        DMA_INTC0(DMA0) = DMA_FLAG_ADD(DMA_CHINTF_RESET_VALUE, DMA_CH3);
        tx_dma_failed = true;
        return;
    }
    if ((flags & TX_DMA_FULL) != 0U) {
        DMA_INTC0(DMA0) = TX_DMA_FULL;
        tx_tail = (tx_tail + tx_dma_count) & (TX_SIZE - 1U);
        tx_dma_count = 0U;
    }
    if (tx_dma_count == 0U && tx_head != tx_tail && !tx_dma_failed) {
        const size_t count = tx_head > tx_tail ? tx_head - tx_tail : TX_SIZE - tx_tail;
        tx_dma_count = count;
        DMA_CH3M0ADDR(DMA0) = (uint32_t)(uintptr_t)&tx[tx_tail];
        DMA_CH3CNT(DMA0) = count;
        DMA_CH3CTL(DMA0) = TX_DMA_CONTROL | DMA_CHXCTL_CHEN;
    }
}

void DMA0_Channel1_IRQHandler(void)
{
    if ((DMA_INTF0(DMA0) & RX_DMA_FULL) != 0U) {
        DMA_INTC0(DMA0) = RX_DMA_FULL;
        ++rx_dma_wraps;
    }
}

static void uart_dma_start(void)
{
    rcu_periph_clock_enable(RCU_DMA0);
    DMA_CH1CTL(DMA0) &= ~DMA_CHXCTL_CHEN;
    while ((DMA_CH1CTL(DMA0) & DMA_CHXCTL_CHEN) != 0U) {}
    DMA_INTC0(DMA0) = DMA_FLAG_ADD(DMA_CHINTF_RESET_VALUE, DMA_CH1);
    DMA_CH1PADDR(DMA0) = (uint32_t)(uintptr_t)&USART_DATA(USART2);
    DMA_CH1M0ADDR(DMA0) = (uint32_t)(uintptr_t)rx;
    DMA_CH1CNT(DMA0) = RX_SIZE;
    DMA_CH1FCTL(DMA0) = 0U; /* single transfers, byte-wide */
    rx_dma_wraps = rx_dma_seen = 0U;
    NVIC_SetPriority(DMA0_Channel1_IRQn, 3U);
    NVIC_ClearPendingIRQ(DMA0_Channel1_IRQn);
    NVIC_EnableIRQ(DMA0_Channel1_IRQn);
    DMA_CH1CTL(DMA0) = DMA_PERIPH_4_SELECT | DMA_PRIORITY_HIGH | DMA_CHXCTL_CMEN |
                        DMA_CHXCTL_MNAGA | DMA_CHXCTL_FTFIE | DMA_CHXCTL_CHEN;
    DMA_CH3CTL(DMA0) &= ~DMA_CHXCTL_CHEN;
    while ((DMA_CH3CTL(DMA0) & DMA_CHXCTL_CHEN) != 0U) {}
    DMA_INTC0(DMA0) = DMA_FLAG_ADD(DMA_CHINTF_RESET_VALUE, DMA_CH3);
    DMA_CH3PADDR(DMA0) = (uint32_t)(uintptr_t)&USART_DATA(USART2);
    DMA_CH3FCTL(DMA0) = 0U;
    tx_dma_count = 0U;
    tx_dma_failed = false;
    NVIC_SetPriority(DMA0_Channel3_IRQn, 3U);
    NVIC_ClearPendingIRQ(DMA0_Channel3_IRQn);
    NVIC_EnableIRQ(DMA0_Channel3_IRQn);
    USART_CTL2(USART2) = USART_CTL2_DENR | USART_CTL2_DENT | USART_CTL2_ERRIE;
}

static int rx_dma_poll(void)
{
    const uint32_t wraps = rx_dma_wraps;
    const uint32_t remaining = DMA_CH1CNT(DMA0);
    const uint32_t flags = DMA_INTF0(DMA0);
    if ((flags & DMA_FLAG_ADD(DMA_INTF_TAEIF | DMA_INTF_SDEIF, DMA_CH1)) != 0U) {
        return RTIOSTREAM_ERROR;
    }
    if (wraps != rx_dma_wraps || remaining == 0U || (flags & RX_DMA_FULL) != 0U) {
        /* Publish the new head on the next foreground poll after the wrap IRQ. */
        return RTIOSTREAM_NO_ERROR;
    }
    const uint32_t produced = wraps * RX_SIZE + RX_SIZE - remaining;
    const uint32_t unread = (rx_head - rx_tail) & (RX_SIZE - 1U);
    const uint32_t added = produced - rx_dma_seen;
    rx_dma_seen = produced;
    rx_head = produced & (RX_SIZE - 1U);
    __DMB();
    if (added >= RX_SIZE - unread) {
        ++cmfoc3_uart_rx_overflows;
        rx_tail = rx_head;
        rx_frame_left = 0U;
        return RTIOSTREAM_ERROR;
    }
    return RTIOSTREAM_NO_ERROR;
}
#endif

static int prepare_rx_frame(size_t head, size_t tail)
{
    const size_t queued = (head - tail) & (RX_SIZE - 1U);
    if (queued == 0U) {
        return RTIOSTREAM_NO_ERROR;
    }
    const uint32_t now = bsp_dwt_cycles();
    if (head != rx_observed_head) {
        rx_observed_head = head;
        rx_progress_cycles = now;
    }
    bool invalid = false;
    if (queued >= SXI_HEADER_BYTES) {
        const size_t payload = (size_t)rx[tail] |
                               ((size_t)rx[(tail + 1U) & (RX_SIZE - 1U)] << 8);
        const size_t total = SXI_HEADER_BYTES + payload + SXI_CHECKSUM_BYTES;
        invalid = payload == 0U || payload > XCP_MAX_CTO_SIZE;
        if (!invalid && queued >= total) {
            rx_frame_left = total;
            rx_progress_cycles = now;
            return RTIOSTREAM_NO_ERROR;
        }
    }
    if (invalid || now - rx_progress_cycles >= SystemCoreClock) {
        rx_tail = head;
        ++cmfoc3_uart_rx_frame_errors;
        return RTIOSTREAM_ERROR;
    }
    return RTIOSTREAM_NO_ERROR;
}
#endif

int rtIOStreamOpen(int argc, void *argv[])
{
    (void)argc;
    (void)argv;
    if (stream_open) {
        return RTIOSTREAM_ERROR;
    }

    const uint32_t pins = GPIO_PIN_10 | GPIO_PIN_11;
    const uint32_t uart_clock = rcu_clock_freq_get(CK_APB1);
    rx_head = rx_tail = tx_head = tx_tail = 0U;
#ifdef CMFOC3_SENSORLESS_MODEL
    rx_frame_left = rx_observed_head = tx_frame_left = 0U;
    tx_writer=0U; tx_staging=false;
    tx_packets=tx_staged=tx_bytes=0U;
    rx_progress_cycles = bsp_dwt_cycles();
#endif
    rcu_periph_clock_enable(RCU_USART2);
    rcu_periph_reset_enable(RCU_USART2RST);
    rcu_periph_reset_disable(RCU_USART2RST);
    gpio_af_set(GPIOC, GPIO_AF_7, pins);
#if UART_BAUD > 115200U
    gpio_output_options_set(GPIOC, GPIO_OTYPE_PP, GPIO_OSPEED_10MHZ, GPIO_PIN_10);
#else
    gpio_output_options_set(GPIOC, GPIO_OTYPE_PP, GPIO_OSPEED_2MHZ, GPIO_PIN_10);
#endif
    /* APB1 48 MHz. In 8x mode bit 3 of the fractional field must stay zero. */
    const uint32_t divisor=(uart_clock+UART_BAUD/2U)/UART_BAUD;
    if(divisor<8U || divisor*UART_BAUD!=uart_clock){return RTIOSTREAM_ERROR;}
    const uint32_t ovs=divisor<16U?USART_CTL0_OVSMOD:0U;
    USART_CTL0(USART2)=ovs;
    USART_BAUD(USART2)=ovs?((divisor/8U)*16U+(divisor%8U)):divisor;
#ifdef CMFOC3_KINCO
    uart_dma_start();
    USART_CTL0(USART2) = ovs | USART_CTL0_UEN | USART_CTL0_TEN | USART_CTL0_REN;
#else
    USART_CTL0(USART2) = ovs | USART_CTL0_UEN | USART_CTL0_TEN | USART_CTL0_REN | USART_CTL0_RBNEIE;
#endif
    gpio_mode_set(GPIOC, GPIO_MODE_AF, GPIO_PUPD_PULLUP, pins);
    NVIC_SetPriority(USART2_IRQn, 3U);
    NVIC_ClearPendingIRQ(USART2_IRQn);
    NVIC_EnableIRQ(USART2_IRQn);
    stream_open = true;
    return UART_STREAM;
}

void USART2_IRQHandler(void)
{
    const uint32_t status = USART_STAT0(USART2);
#ifdef CMFOC3_KINCO
    if ((status & UART_ERRORS) != 0U) {
        (void)USART_DATA(USART2); /* STAT0 + DATA clears the latched error. */
        cmfoc3_uart_error_flags |= status & UART_ERRORS;
        ++cmfoc3_uart_rx_errors;
    }
#else
    if ((status & (USART_STAT0_RBNE | UART_ERRORS)) != 0U) {
        const uint8_t byte = (uint8_t)USART_DATA(USART2);
        const size_t next = (rx_head + 1U) & (RX_SIZE - 1U);
        if ((status & UART_ERRORS) != 0U) {
            ++cmfoc3_uart_rx_errors;
        } else if (next == rx_tail) {
            ++cmfoc3_uart_rx_overflows;
        } else {
            rx[rx_head] = byte;
            rx_head = next;
        }
    }
    if ((status & USART_STAT0_TBE) != 0U && (USART_CTL0(USART2) & USART_CTL0_TBEIE) != 0U) {
        if (tx_tail == tx_head) {
            USART_CTL0(USART2) &= ~USART_CTL0_TBEIE;
        } else {
            USART_DATA(USART2) = tx[tx_tail];
            tx_tail = (tx_tail + 1U) & (TX_SIZE - 1U);
        }
    }
#endif
}

int rtIOStreamRecv(int stream, void *dst, size_t size, size_t *received)
{
    *received = 0U;
    if (stream != UART_STREAM || !stream_open) {
        return RTIOSTREAM_ERROR;
    }

#ifdef CMFOC3_KINCO
    if (rx_dma_poll() != RTIOSTREAM_NO_ERROR) {
        return RTIOSTREAM_ERROR;
    }
#endif
    uint8_t *out = dst;
    const size_t head = rx_head;
    size_t tail = rx_tail;
#ifdef CMFOC3_SENSORLESS_MODEL
    if (rx_frame_left == 0U) {
        const int status = prepare_rx_frame(head, tail);
        if (status != RTIOSTREAM_NO_ERROR || rx_frame_left == 0U) {
            return status;
        }
    }
    if (size > rx_frame_left) {
        size = rx_frame_left;
    }
#endif
    while (*received < size && tail != head) {
        out[(*received)++] = rx[tail];
        tail = (tail + 1U) & (RX_SIZE - 1U);
    }
    rx_tail = tail;
#ifdef CMFOC3_SENSORLESS_MODEL
    rx_frame_left -= *received;
#endif
    return RTIOSTREAM_NO_ERROR;
}

int rtIOStreamSend(int stream, const void *src, size_t size, size_t *sent)
{
    *sent = 0U;
    if (stream != UART_STREAM || !stream_open) {
        return RTIOSTREAM_ERROR;
    }

    const uint8_t *data = src;
#ifdef CMFOC3_KINCO
    if (tx_dma_failed) {
        return RTIOSTREAM_ERROR;
    }
#endif
    size_t head = tx_head;
#ifdef CMFOC3_SENSORLESS_MODEL
    head = tx_writer;
#endif
    const size_t free_bytes = (tx_tail - head - 1U) & (TX_SIZE - 1U);
#ifdef CMFOC3_SENSORLESS_MODEL
    if (tx_frame_left == 0U && size == SXI_HEADER_BYTES) {
        const size_t payload = (size_t)data[0] | ((size_t)data[1] << 8);
        const size_t total = SXI_HEADER_BYTES + payload + SXI_CHECKSUM_BYTES;
        if (total < TX_SIZE && total > free_bytes) {
            return RTIOSTREAM_NO_ERROR;
        }
        tx_frame_left = total;
        tx_staging = total < TX_SIZE;
    }
#endif
    /* Backpressure before starting a packet keeps the XCP send path nonblocking. */
    if (size > free_bytes && size < TX_SIZE) {
        return RTIOSTREAM_NO_ERROR;
    }
    const size_t count = size < free_bytes ? size : free_bytes;
    for (size_t i = 0U; i < count; ++i) {
        tx[head] = data[i];
        head = (head + 1U) & (TX_SIZE - 1U);
    }
#ifdef CMFOC3_SENSORLESS_MODEL
    /* Publish a complete SxI frame to DMA, including its checksum. Oversized
       transfers still stream progressively to avoid waiting on our own tail. */
    tx_writer=head;
    tx_bytes+=count;
    if (tx_frame_left != 0U) {
        if(count>tx_frame_left){return RTIOSTREAM_ERROR;}
        tx_frame_left-=count;
        if(tx_staging && tx_frame_left){*sent=count;return RTIOSTREAM_NO_ERROR;}
        if(!tx_frame_left && tx_staging){++tx_staged;}
    }
    if(count){++tx_packets;}
#endif
    if (count != 0U) {
#ifdef CMFOC3_KINCO
        __DMB();
#endif
        tx_head = head;
#ifdef CMFOC3_KINCO
        if (tx_dma_count == 0U) {
            NVIC_SetPendingIRQ(DMA0_Channel3_IRQn);
        }
#else
        USART_CTL0(USART2) |= USART_CTL0_TBEIE;
#endif
    }
    *sent = count;
    return RTIOSTREAM_NO_ERROR;
}

int rtIOStreamClose(int stream)
{
    if (stream != UART_STREAM || !stream_open) {
        return RTIOSTREAM_ERROR;
    }

    const uint32_t start = bsp_dwt_cycles();
    const uint32_t timeout_cycles = SystemCoreClock / 2U;
    bool drained;
    do {
        drained = (tx_head == tx_tail) && ((USART_STAT0(USART2) & USART_STAT0_TC) != 0U);
    } while (!drained && bsp_dwt_cycles() - start < timeout_cycles);

    NVIC_DisableIRQ(USART2_IRQn);
#ifdef CMFOC3_KINCO
    USART_CTL2(USART2) = 0U;
    NVIC_DisableIRQ(DMA0_Channel1_IRQn);
    DMA_CH1CTL(DMA0) &= ~DMA_CHXCTL_CHEN;
    while ((DMA_CH1CTL(DMA0) & DMA_CHXCTL_CHEN) != 0U) {}
    DMA_INTC0(DMA0) = DMA_FLAG_ADD(DMA_CHINTF_RESET_VALUE, DMA_CH1);
    NVIC_ClearPendingIRQ(DMA0_Channel1_IRQn);
    NVIC_DisableIRQ(DMA0_Channel3_IRQn);
    DMA_CH3CTL(DMA0) &= ~DMA_CHXCTL_CHEN;
    while ((DMA_CH3CTL(DMA0) & DMA_CHXCTL_CHEN) != 0U) {}
    DMA_INTC0(DMA0) = DMA_FLAG_ADD(DMA_CHINTF_RESET_VALUE, DMA_CH3);
    NVIC_ClearPendingIRQ(DMA0_Channel3_IRQn);
#endif
    USART_CTL0(USART2) = 0U;
    NVIC_ClearPendingIRQ(USART2_IRQn);
    stream_open = false;
    if (!drained) {
        ++cmfoc3_uart_tx_drain_timeouts;
        return RTIOSTREAM_ERROR;
    }
    return RTIOSTREAM_NO_ERROR;
}

