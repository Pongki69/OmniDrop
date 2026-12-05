import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

/// AES-256-GCM for 1 MiB transfer chunks, using the fastest backend that does
/// not block the Flutter UI thread or the Android main (input) thread.
///
/// Output of [seal] is `cipherText || 16-byte tag`, the same layout the
/// transfer protocol has always used, so every backend is wire compatible.
abstract class ChunkCipher {
  static const int tagLength = 16;

  static Future<ChunkCipher> create(List<int> key) async {
    if (key.length != 32) throw ArgumentError('AES-256 key must be 32 bytes.');
    final keyBytes = Uint8List.fromList(key);
    if (Platform.isAndroid) {
      final android = _AndroidChunkCipher(keyBytes);
      if (await android.isAvailable()) return android;
    } else if (Platform.isWindows) {
      try {
        return _WindowsChunkCipher(keyBytes);
      } catch (_) {
        // Fall through to the portable implementation.
      }
    }
    return _PortableChunkCipher(keyBytes);
  }

  Future<Uint8List> seal(Uint8List clear, Uint8List nonce, Uint8List aad);

  /// Throws [SecretBoxAuthenticationError] if the chunk was tampered with.
  Future<Uint8List> open(Uint8List sealed, Uint8List nonce, Uint8List aad);

  void dispose() {}
}

/// Android: javax.crypto (BoringSSL / ARMv8 AES instructions) on a background
/// platform task queue, so encryption never runs on the main thread that
/// delivers touch input.
class _AndroidChunkCipher extends ChunkCipher {
  _AndroidChunkCipher(this._key);
  static const _channel = MethodChannel('com.omnidrop/chunk_cipher');
  static bool? _available;
  final Uint8List _key;

  Future<bool> isAvailable() async {
    if (_available != null) return _available!;
    try {
      _available = await _channel.invokeMethod<bool>('ping') == true;
    } on MissingPluginException {
      _available = false;
    } on PlatformException {
      _available = false;
    }
    return _available!;
  }

  @override
  Future<Uint8List> seal(Uint8List clear, Uint8List nonce, Uint8List aad) async =>
      (await _channel.invokeMethod<Uint8List>('seal', {
        'key': _key,
        'nonce': nonce,
        'aad': aad,
        'data': clear,
      }))!;

  @override
  Future<Uint8List> open(Uint8List sealed, Uint8List nonce, Uint8List aad) async {
    try {
      return (await _channel.invokeMethod<Uint8List>('open', {
        'key': _key,
        'nonce': nonce,
        'aad': aad,
        'data': sealed,
      }))!;
    } on PlatformException catch (error) {
      if (error.code == 'AUTH_FAILED') {
        throw SecretBoxAuthenticationError();
      }
      rethrow;
    }
  }
}

/// Fallback for platforms without a dedicated backend.
class _PortableChunkCipher extends ChunkCipher {
  _PortableChunkCipher(this._key);
  static final _aes = AesGcm.with256bits();
  final Uint8List _key;
  late final SecretKey _secretKey = SecretKey(_key);

  @override
  Future<Uint8List> seal(Uint8List clear, Uint8List nonce, Uint8List aad) async {
    final box = await _aes.encrypt(clear, secretKey: _secretKey, nonce: nonce, aad: aad);
    final out = Uint8List(box.cipherText.length + ChunkCipher.tagLength);
    out.setRange(0, box.cipherText.length, box.cipherText);
    out.setRange(box.cipherText.length, out.length, box.mac.bytes);
    return out;
  }

  @override
  Future<Uint8List> open(Uint8List sealed, Uint8List nonce, Uint8List aad) async {
    final split = sealed.length - ChunkCipher.tagLength;
    final clear = await _aes.decrypt(
        SecretBox(Uint8List.sublistView(sealed, 0, split),
            nonce: nonce, mac: Mac(Uint8List.sublistView(sealed, split))),
        secretKey: _secretKey,
        aad: aad);
    return clear is Uint8List ? clear : Uint8List.fromList(clear);
  }
}

// ---------------------------------------------------------------------------
// Windows: CNG (bcrypt.dll) AES-GCM, hardware accelerated with AES-NI. A 1 MiB
// chunk takes well under a millisecond, so it runs inline.
// ---------------------------------------------------------------------------

final class _AuthInfo extends Struct {
  @Uint32()
  external int cbSize;
  @Uint32()
  external int dwInfoVersion;
  external Pointer<Uint8> pbNonce;
  @Uint32()
  external int cbNonce;
  external Pointer<Uint8> pbAuthData;
  @Uint32()
  external int cbAuthData;
  external Pointer<Uint8> pbTag;
  @Uint32()
  external int cbTag;
  external Pointer<Uint8> pbMacContext;
  @Uint32()
  external int cbMacContext;
  @Uint32()
  external int cbAAD;
  @Uint64()
  external int cbData;
  @Uint32()
  external int dwFlags;
}

typedef _OpenAlgNative = Int32 Function(
    Pointer<IntPtr>, Pointer<Utf16>, Pointer<Utf16>, Uint32);
typedef _OpenAlg = int Function(
    Pointer<IntPtr>, Pointer<Utf16>, Pointer<Utf16>, int);
typedef _SetPropNative = Int32 Function(
    IntPtr, Pointer<Utf16>, Pointer<Uint8>, Uint32, Uint32);
typedef _SetProp = int Function(int, Pointer<Utf16>, Pointer<Uint8>, int, int);
typedef _GenKeyNative = Int32 Function(IntPtr, Pointer<IntPtr>, Pointer<Uint8>,
    Uint32, Pointer<Uint8>, Uint32, Uint32);
typedef _GenKey = int Function(
    int, Pointer<IntPtr>, Pointer<Uint8>, int, Pointer<Uint8>, int, int);
typedef _CryptNative = Int32 Function(
    IntPtr,
    Pointer<Uint8>,
    Uint32,
    Pointer<_AuthInfo>,
    Pointer<Uint8>,
    Uint32,
    Pointer<Uint8>,
    Uint32,
    Pointer<Uint32>,
    Uint32);
typedef _Crypt = int Function(int, Pointer<Uint8>, int, Pointer<_AuthInfo>,
    Pointer<Uint8>, int, Pointer<Uint8>, int, Pointer<Uint32>, int);
typedef _CloseNative = Int32 Function(IntPtr, Uint32);
typedef _Close = int Function(int, int);
typedef _DestroyNative = Int32 Function(IntPtr);
typedef _Destroy = int Function(int);

class _BCrypt {
  _BCrypt._(DynamicLibrary lib)
      : openAlgorithm = lib.lookupFunction<_OpenAlgNative, _OpenAlg>(
            'BCryptOpenAlgorithmProvider'),
        setProperty =
            lib.lookupFunction<_SetPropNative, _SetProp>('BCryptSetProperty'),
        generateKey = lib.lookupFunction<_GenKeyNative, _GenKey>(
            'BCryptGenerateSymmetricKey'),
        encrypt = lib.lookupFunction<_CryptNative, _Crypt>('BCryptEncrypt'),
        decrypt = lib.lookupFunction<_CryptNative, _Crypt>('BCryptDecrypt'),
        closeAlgorithm = lib.lookupFunction<_CloseNative, _Close>(
            'BCryptCloseAlgorithmProvider'),
        destroyKey =
            lib.lookupFunction<_DestroyNative, _Destroy>('BCryptDestroyKey');

  static final _BCrypt instance = _BCrypt._(DynamicLibrary.open('bcrypt.dll'));

  final _OpenAlg openAlgorithm;
  final _SetProp setProperty;
  final _GenKey generateKey;
  final _Crypt encrypt;
  final _Crypt decrypt;
  final _Close closeAlgorithm;
  final _Destroy destroyKey;

  /// One GCM algorithm provider for the whole process.
  late final int gcmProvider = () {
    final handle = calloc<IntPtr>();
    final name = 'AES'.toNativeUtf16();
    final property = 'ChainingMode'.toNativeUtf16();
    final mode = 'ChainingModeGCM'.toNativeUtf16();
    try {
      _check(openAlgorithm(handle, name, nullptr, 0), 'open AES');
      final provider = handle.value;
      final status = setProperty(provider, property, mode.cast<Uint8>(),
          ('ChainingModeGCM'.length + 1) * 2, 0);
      if (status != 0) {
        closeAlgorithm(provider, 0);
        _check(status, 'select GCM');
      }
      return provider;
    } finally {
      calloc.free(handle);
      calloc.free(name);
      calloc.free(property);
      calloc.free(mode);
    }
  }();

  static void _check(int status, String step) {
    if (status != 0) {
      throw StateError(
          'Windows crypto failed to $step (0x${(status & 0xffffffff).toRadixString(16)}).');
    }
  }
}

class _WindowsChunkCipher extends ChunkCipher {
  _WindowsChunkCipher(Uint8List key) {
    final api = _BCrypt.instance;
    final handle = calloc<IntPtr>();
    final keyBuffer = calloc<Uint8>(key.length);
    try {
      keyBuffer.asTypedList(key.length).setAll(0, key);
      _BCrypt._check(
          api.generateKey(api.gcmProvider, handle, nullptr, 0, keyBuffer,
              key.length, 0),
          'import key');
      _key = handle.value;
    } finally {
      calloc.free(handle);
      calloc.free(keyBuffer);
    }
  }

  static const int _authTagMismatch = 0xC000A002;
  late final int _key;
  bool _disposed = false;

  // Reused native buffers; grown on demand. Calls are synchronous, so a single
  // set of buffers per cipher is safe.
  Pointer<Uint8> _in = nullptr;
  Pointer<Uint8> _out = nullptr;
  int _capacity = 0;
  final Pointer<Uint8> _nonce = calloc<Uint8>(12);
  final Pointer<Uint8> _tag = calloc<Uint8>(ChunkCipher.tagLength);
  Pointer<Uint8> _aad = calloc<Uint8>(64);
  int _aadCapacity = 64;
  final Pointer<_AuthInfo> _info = calloc<_AuthInfo>();
  final Pointer<Uint32> _written = calloc<Uint32>();

  void _ensure(int length, int aadLength) {
    if (length > _capacity) {
      if (_capacity > 0) {
        calloc.free(_in);
        calloc.free(_out);
      }
      _capacity = length;
      _in = calloc<Uint8>(length);
      _out = calloc<Uint8>(length);
    }
    if (aadLength > _aadCapacity) {
      calloc.free(_aad);
      _aadCapacity = aadLength;
      _aad = calloc<Uint8>(aadLength);
    }
  }

  void _prepare(Uint8List nonce, Uint8List aad) {
    if (nonce.length != 12) throw ArgumentError('GCM nonce must be 12 bytes.');
    _nonce.asTypedList(12).setAll(0, nonce);
    if (aad.isNotEmpty) _aad.asTypedList(aad.length).setAll(0, aad);
    _info.ref
      ..cbSize = sizeOf<_AuthInfo>()
      ..dwInfoVersion = 1
      ..pbNonce = _nonce
      ..cbNonce = 12
      ..pbAuthData = aad.isEmpty ? nullptr : _aad
      ..cbAuthData = aad.length
      ..pbTag = _tag
      ..cbTag = ChunkCipher.tagLength
      ..pbMacContext = nullptr
      ..cbMacContext = 0
      ..cbAAD = 0
      ..cbData = 0
      ..dwFlags = 0;
  }

  @override
  Future<Uint8List> seal(Uint8List clear, Uint8List nonce, Uint8List aad) async {
    if (_disposed) throw StateError('Cipher was disposed.');
    final length = clear.length;
    _ensure(length == 0 ? 1 : length, aad.length);
    _prepare(nonce, aad);
    if (length > 0) _in.asTypedList(length).setAll(0, clear);
    _BCrypt._check(
        _BCrypt.instance.encrypt(_key, length == 0 ? nullptr : _in, length,
            _info, nullptr, 0, length == 0 ? nullptr : _out, length, _written, 0),
        'encrypt');
    final out = Uint8List(length + ChunkCipher.tagLength);
    if (length > 0) out.setRange(0, length, _out.asTypedList(length));
    out.setRange(length, out.length, _tag.asTypedList(ChunkCipher.tagLength));
    return out;
  }

  @override
  Future<Uint8List> open(Uint8List sealed, Uint8List nonce, Uint8List aad) async {
    if (_disposed) throw StateError('Cipher was disposed.');
    final length = sealed.length - ChunkCipher.tagLength;
    if (length < 0) throw SecretBoxAuthenticationError();
    _ensure(length == 0 ? 1 : length, aad.length);
    _prepare(nonce, aad);
    if (length > 0) {
      _in.asTypedList(length).setAll(0, Uint8List.sublistView(sealed, 0, length));
    }
    _tag
        .asTypedList(ChunkCipher.tagLength)
        .setAll(0, Uint8List.sublistView(sealed, length));
    final status = _BCrypt.instance.decrypt(_key, length == 0 ? nullptr : _in,
        length, _info, nullptr, 0, length == 0 ? nullptr : _out, length,
        _written, 0);
    if ((status & 0xffffffff) == _authTagMismatch) {
      throw SecretBoxAuthenticationError();
    }
    _BCrypt._check(status, 'decrypt');
    return Uint8List.fromList(_out.asTypedList(length));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _BCrypt.instance.destroyKey(_key);
    if (_capacity > 0) {
      calloc.free(_in);
      calloc.free(_out);
    }
    calloc.free(_nonce);
    calloc.free(_tag);
    calloc.free(_aad);
    calloc.free(_info);
    calloc.free(_written);
  }
}
