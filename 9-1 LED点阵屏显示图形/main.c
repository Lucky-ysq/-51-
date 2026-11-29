#include <REGX52.H> 
#include "Delay.h"
sbit RCK = P3^5; // 输出数据 
sbit SCK = P3^6; // 时钟信号
sbit SER = P3^4; // 串行数据输入

// 控制74HC595芯片的函数
void _74HC595_WriteByte(unsigned char Byte){
    unsigned char i;
    for(i=0;i<8;i++){
        SER = Byte&(0x80>>i); // 取最高位
        SCK = 1; // 下降沿时钟信号
        SCK = 0; // 上升沿时钟信号
    }
    RCK = 1;
	RCK = 0; // 输出数据
}

// 显示动画
void ShowCartoon(unsigned char Column, unsigned char Data){
    _74HC595_WriteByte(Data);
    P0=~(0x80>>Column); // 选择列
    Delay(1); // 延时
    P0=0xFF; // 关闭所有列
}             


void main(){
    SCK=0;
    RCK=0;
    while(1){
        ShowCartoon(0,0x38);
        ShowCartoon(1,0x7C);
        ShowCartoon(2,0x7E);
        ShowCartoon(3,0x3F);
        ShowCartoon(4,0x3F);
        ShowCartoon(5,0x7E);
        ShowCartoon(6,0x7C);
        ShowCartoon(7,0x38);
    }
}
