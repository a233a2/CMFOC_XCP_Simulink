#include "mex.h"
extern void run_dual(void);
void mexFunction(int nl,mxArray **pl,int nr,const mxArray **pr)
{
    run_dual();
}
