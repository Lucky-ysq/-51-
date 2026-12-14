#include <REGX52.H>
sbit LED1 = P2^0;

void Delay(unsigned int t){
    while(t--);
}

void main(){
    unsigned char Time,i;
    while(1){
        for(Time = 0;Time < 100;Time++){
            for(i = 0;i < 20;i++){
                LED1 = 0;
                Delay(Time);
                LED1 = 1;
                Delay(100-Time);
            }
        }
        for(Time = 0;Time < 100;Time++){
            for(i = 0;i < 20;i++){
                LED1 = 1;
                Delay(Time);
                LED1 = 0;
                Delay(100-Time);
            }
        }
    }
}
