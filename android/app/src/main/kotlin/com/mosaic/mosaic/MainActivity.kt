package com.mosaic.mosaic

import com.ryanheise.audioservice.AudioServiceActivity

// audio_service 要求主界面继承 AudioServiceActivity：通知栏、锁屏和界面共用同一个 Flutter 引擎（ADR-0009）
class MainActivity : AudioServiceActivity()
