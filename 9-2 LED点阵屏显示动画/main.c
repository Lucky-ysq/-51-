#include <REGX52.H> 
#include "Delay.h"
#include "MaxLed.h"

unsigned char code CartoonData[]={
0xFF,0x08,0x08,0xFF,0x00,0x0E,0x15,0x15,
0x15,0x0C,0x00,0xFE,0x01,0x02,0x00,0xFE,
0x01,0x02,0x00,0x06,0x09,0x09,0x06,0x00,
0xFD,0x00,0x00,0x00,0x00,0x00,0x00,0x00,

}; // 动画数据

void main(){
    unsigned char i,step,count;
    MaxLed_Init();
    while(1){
        for(i=0;i<8;i++){
            ShowCartoon(i,CartoonData[(i+step)% 32] );
            Delay(1);
        }
        count++;
        //  当count大于10时，执行某些操作
        if(count > 10){
            // 执行某些操作
            step++;
            count = 0; // 重置count
            if( step > 24){
                step = 0; // 重置step
            }
        }
    }
}
