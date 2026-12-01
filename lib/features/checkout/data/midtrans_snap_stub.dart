void openMidtransSnap({
  required String snapToken,
  required void Function() onSuccess,
  required void Function() onPending,
  required void Function(String message) onError,
  required void Function() onClose,
}) {
  onError('Snap.js hanya tersedia di Flutter Web.');
}
