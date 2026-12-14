#include <REGX52.H>
#include "Delay.h"
#include "Desktop.h"
#include "Timer.h"
#include "Key.h"
sbit Motor = P1^0;
unsigned int counter,compare;
unsigned int keyNum,speed;
void main(){
    Timer0Init();
    while(1){
        keyNum = getKey();
        if(keyNum == 1){
            speed++;
            speed %= 4;
            if(speed==0){compare = 0;}
            if(speed==1){compare = 50;}
            if(speed==2){compare = 75;}
            if(speed==3){compare = 100;}
            
        }
        Desktop(1,speed);
    }
}


void Timer0_Routine() interrupt 1
{
	TL0 = 0x9C;		//设置定时初值
	TH0 = 0xFF;		//设置定时初值
    counter++;
    counter %= 100;
    if(counter < compare){
        // 执行某些操作
        Motor = 1;
    }else{
        // 执行其他操作
        Motor  = 0;
    }

}