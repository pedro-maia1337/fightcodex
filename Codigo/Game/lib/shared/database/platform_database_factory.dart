// dart:ffi não existe na web, então a factory nativa só é importada fora dela.
export 'platform_database_factory_web.dart'
    if (dart.library.ffi) 'platform_database_factory_io.dart';
