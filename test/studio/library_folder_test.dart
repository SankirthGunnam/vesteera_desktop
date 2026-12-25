import 'package:flutter_test/flutter_test.dart';
import 'package:vesteera_desktop/studio/studio_settings.dart';

void main() {
  test('the sandbox container is mapped back to the real home', () {
    expect(realHome('/Users/a/Library/Containers/com.x.y/Data'), '/Users/a');
    expect(realHome('/Users/a'), '/Users/a');
  });

  test('a folder inside the app container is not a usable library', () {
    expect(
      isContainerPath('/Users/a/Library/Containers/com.x/Data/Documents/V'),
      isTrue,
    );
    expect(isContainerPath('/Users/a/Documents/Vesteera'), isFalse);
  });
}
