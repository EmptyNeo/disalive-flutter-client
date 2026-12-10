import 'package:bloc/bloc.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:disalive/domain/repositories/gifs_repository.dart';

sealed class GifCropEvent {}

class GifCropRequested extends GifCropEvent {
  GifCropRequested(this.image, this.x, this.y, this.width, this.height);

  final UploadFile image;
  final int x;
  final int y;
  final int width;
  final int height;
}

enum GifCropStatus { idle, loading, success, failure }

class GifCropState {
  const GifCropState(this.status, {this.file, this.error});

  final GifCropStatus status;
  final UploadFile? file;
  final String? error;
}

class GifCropBloc extends Bloc<GifCropEvent, GifCropState> {
  GifCropBloc(GifsRepository repository)
    : super(const GifCropState(GifCropStatus.idle)) {
    on<GifCropRequested>((event, emit) async {
      emit(const GifCropState(GifCropStatus.loading));
      final result = await repository.crop(
        event.image,
        x: event.x,
        y: event.y,
        width: event.width,
        height: event.height,
      );
      if (emit.isDone) return;
      result.fold(
        (failure) =>
            emit(GifCropState(GifCropStatus.failure, error: failure.message)),
        (bytes) => emit(
          GifCropState(
            GifCropStatus.success,
            file: UploadFile.fromBytes(bytes, name: 'cropped.gif'),
          ),
        ),
      );
    });
  }
}
