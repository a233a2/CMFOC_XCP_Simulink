#include "mex.h"
extern void test_tune(const float *good,const float *bad,float *trace);
void mexFunction(int nl,mxArray **pl,int nr,const mxArray **pr)
{
    if(nr!=2 || nl!=1 || !mxIsSingle(pr[0]) || !mxIsSingle(pr[1]) ||
       mxGetNumberOfElements(pr[0])!=28 || mxGetNumberOfElements(pr[1])!=28)
        mexErrMsgTxt("Two single calibration packets required");
    pl[0]=mxCreateNumericMatrix(2500,4,mxSINGLE_CLASS,mxREAL);
    test_tune((const float *)mxGetData(pr[0]),(const float *)mxGetData(pr[1]),(float *)mxGetData(pl[0]));
}
