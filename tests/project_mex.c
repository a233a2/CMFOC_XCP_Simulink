#include "mex.h"
extern void test_irq(void);
void mexFunction(int nl,mxArray **pl,int nr,const mxArray **pr)
{
    test_irq();
}
