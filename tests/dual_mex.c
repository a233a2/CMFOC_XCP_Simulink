#include "mex.h"
extern void run_as5600(void);
extern void run_dual(void);
void mexFunction(int nl,mxArray **pl,int nr,const mxArray **pr)
{
    run_as5600();run_dual();
}
