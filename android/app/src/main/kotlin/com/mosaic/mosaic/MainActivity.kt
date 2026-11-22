package com.mosaic.mosaic

import com.ryanheise.audioservice.AudioServiceActivity

// P2-1 技术验证：audio_service 要求主界面继承 AudioServiceActivity（共用同一个 Flutter 引擎）
class MainActivity : AudioServiceActivity()
