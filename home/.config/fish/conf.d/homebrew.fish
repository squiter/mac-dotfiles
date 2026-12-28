if test -x /opt/homebrew/bin/brew
    /opt/homebrew/bin/brew shellenv | source
end

if set -q HOMEBREW_PREFIX; and test -x "$HOMEBREW_PREFIX/bin/sdkmanager"
    set -q ANDROID_HOME; or set -gx ANDROID_HOME "$HOME/Library/Android/sdk"
    fish_add_path -P "$ANDROID_HOME/cmdline-tools/latest/bin" "$ANDROID_HOME/platform-tools" "$ANDROID_HOME/emulator"
    if not set -q JAVA_HOME; and test -d "$HOMEBREW_PREFIX/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"
        set -gx JAVA_HOME "$HOMEBREW_PREFIX/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"
        fish_add_path -P "$JAVA_HOME/bin"
    end
end
