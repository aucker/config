function qrpass --description "Show password as QR code"
    if test (count $argv) -ne 1
        pass $argv
        return
    end
    qrsend (pass $argv[1] | head -n1)
end
