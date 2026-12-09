/// Illuminate\Encryption ported to Dart (AES-256-CBC + HMAC-SHA256 compatible with Laravel APP_KEY).
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

import '../contracts/contracts.dart';

part 'decrypt_exception.dart';
part 'encrypter_impl.dart';
