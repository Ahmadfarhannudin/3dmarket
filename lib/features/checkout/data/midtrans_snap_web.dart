import 'dart:js_interop';

@JS('openMidtransSnap')
external void _openMidtransSnap(
  String snapToken,
  JSFunction onSuccess,
  JSFunction onPending,
  JSFunction onError,
  JSFunction onClose,
);

void openMidtransSnap({
  required String snapToken,
  required void Function() onSuccess,
  required void Function() onPending,
  required void Function(String message) onError,
  required void Function() onClose,
}) {
  _openMidtransSnap(
    snapToken,
    onSuccess.toJS,
    onPending.toJS,
    ((JSString msg) => onError(msg.toDart)).toJS,
    onClose.toJS,
  );
}
