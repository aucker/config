function asend --description "Send text to Android device via ADB"
    if test (count $argv) -ne 1
        echo "No argument given"
        return
    end
    adb shell input text (echo $argv[1] | sed -e 's/ /%s/g' -e 's/\([#[()<>{}$|;&*\\~"\'`]\)/\\\\\1/g')
end
