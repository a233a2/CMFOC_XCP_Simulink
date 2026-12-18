/* Standalone build and Monitor & Tune must produce the same waiting XCP server. */
#ifdef ON_TARGET_WAIT_FOR_START
#undef ON_TARGET_WAIT_FOR_START
#endif
#define ON_TARGET_WAIT_FOR_START 1
