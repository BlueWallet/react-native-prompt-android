import { NativeModules } from 'react-native';

export default function prompt(title, message, callbackOrButtons, options = {}) {
    const buttons = typeof callbackOrButtons === 'function'
        ? [{ style: 'cancel' }, { onPress: callbackOrButtons }]
        : callbackOrButtons || [{}];
    NativeModules.PromptNative.show(
        title || '',
        message || '',
        buttons.map(({ text, style }) => ({ ...(text != null && { text }), style: style || 'default' })),
        { type: options.type || 'plain-text', defaultValue: options.defaultValue || '', keyboardType: options.keyboardType || 'default' },
        (error, index, value) => {
            if (error) {
                if (options.onError) options.onError(new Error(error));
                else if (buttons.find(button => button.style === 'cancel')?.onPress) buttons.find(button => button.style === 'cancel').onPress();
                else console.error(error);
                return;
            }
            buttons[index]?.onPress?.(value);
        },
    );
}
