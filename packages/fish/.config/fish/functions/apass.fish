function apass --description "Send password to Android device"
    if test (count $argv) -ne 1
        pass $argv
        return
    end
    asend (pass $argv[1] | head -n1)
end
