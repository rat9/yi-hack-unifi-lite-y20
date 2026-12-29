var APP = APP || {};

APP.maintenance = (function($) {

    function init() {
        registerEventHandler();
        setRebootStatus("Camera is online.");
        getFwStatus();
        getWdLog();
        soundClean('status');
    }

    function registerEventHandler() {
        $(document).on("click", '#button-save', function(e) {
            saveConfig();
        });
        $(document).on("click", '#button-load', function(e) {
            loadConfig();
        });
        $(document).on("click", '#button-reboot', function(e) {
            rebootCamera();
        });
        $(document).on("click", '#button-reset', function(e) {
            resetCamera();
        });
        $(document).on("click", '#button-wdlog', function(e) {
            getWdLog();
        });
        $(document).on("click", '#button-sc-off', function(e) {
            soundClean('off');
        });
        $(document).on("click", '#button-sc-on', function(e) {
            soundClean('on');
        });
        $(document).on("click", '#button-resources', function(e) {
            getResources();
        });
        $(document).on("click", '#button-fw-upload', function(e) {
            uploadFirmware();
        });
    }

    function getWdLog() {
        $('#button-wdlog').attr("disabled", true);
        $.ajax({
            type: "GET",
            url: 'cgi-bin/wd_log.sh',
            dataType: "text",
            cache: false,
            error: function(response) {
                $('#wd-log').val("Error reading the watchdog log");
            },
            success: function(text) {
                var box = $('#wd-log');
                box.val(text);
                box.scrollTop(box[0].scrollHeight);
            },
            complete: function() {
                $('#button-wdlog').attr("disabled", false);
            }
        });
    }

    // unifi-lite: microphone clean-up in Yi's rmm, action = status, off or on
    function soundClean(action) {
        $('#button-sc-off, #button-sc-on').attr("disabled", true);
        $('#soundclean').val("Please wait...");
        $.ajax({
            type: "GET",
            url: 'cgi-bin/soundclean.sh?action=' + action,
            dataType: "text",
            cache: false,
            timeout: 60000,
            error: function(response) {
                $('#soundclean').val("No answer from the camera, try again.");
            },
            success: function(text) {
                $('#soundclean').val(text.trim());
            },
            complete: function() {
                $('#button-sc-off, #button-sc-on').attr("disabled", false);
            }
        });
    }

    // unifi-lite: only runs when asked, measuring adds load itself
    function getResources() {
        $('#button-resources').attr("disabled", true);
        $('#resources').val("Measuring, please wait...");
        $.ajax({
            type: "GET",
            url: 'cgi-bin/resources.sh',
            dataType: "text",
            cache: false,
            timeout: 60000,
            error: function(response) {
                $('#resources').val("Error measuring, try again.");
            },
            success: function(text) {
                $('#resources').val(text);
            },
            complete: function() {
                $('#button-resources').attr("disabled", false);
            }
        });
    }

    // unifi-lite: upload a firmware file over Wi-Fi. The file is sent as the
    // raw request body; fw_upload.sh checks it (model, UniFi-Lite version),
    // stages the new yi-hack-v5 folder on the SD card and reboots. The swap
    // happens at the next boot, the configuration (etc) is kept.
    function uploadFirmware() {
        var file = document.getElementById('fw-upload-file').files[0];
        if (!file) {
            alert("Choose a firmware file first.");
            return;
        }
        if (!/\.tgz$/i.test(file.name)) {
            alert("The firmware file must be a .tgz file.");
            return;
        }
        if (!confirm("Upload " + file.name + ", install it and reboot the camera?")) {
            return;
        }

        $('#button-fw-upload').attr("disabled", true);
        setFwStatus("Uploading " + file.name + "...");

        var xhr = new XMLHttpRequest();
        xhr.open('POST', 'cgi-bin/fw_upload.sh', true);
        xhr.setRequestHeader('Content-Type', 'application/octet-stream');
        xhr.upload.onprogress = function(e) {
            if (e.lengthComputable) {
                var pct = Math.round(e.loaded * 100 / e.total);
                $('#fw-upload-bar').css('width', pct + '%');
                setFwStatus("Uploading " + file.name + ": " + pct + " %" + (pct == 100 ? " - checking and unpacking, please wait..." : ""));
            }
        };
        xhr.onload = function() {
            var res = null;
            try {
                res = JSON.parse(xhr.responseText);
            } catch (err) {
            }
            if (xhr.status == 200 && res && res.error == "false") {
                setFwStatus(res.message);
                waitForUpgrade();
            } else {
                setFwStatus("Upload failed: " + (res ? res.message : ("HTTP " + xhr.status)));
                $('#fw-upload-bar').css('width', '0');
                $('#button-fw-upload').attr("disabled", false);
            }
        };
        xhr.onerror = function() {
            setFwStatus("Upload failed: connection error.");
            $('#fw-upload-bar').css('width', '0');
            $('#button-fw-upload').attr("disabled", false);
        };
        xhr.send(file);
    }

    function saveConfig() {
        $('#button-save').attr("disabled", true);
        var xhr = new XMLHttpRequest();
        xhr.open('GET', 'cgi-bin/save.sh', true);
        xhr.responseType = 'blob';
        xhr.onload = function(e) {
            if (xhr.status == 200) {
                var myBlob = xhr.response;
                var url = URL.createObjectURL(myBlob);
                var $a = $('<a />', {
                    'href': url,
                    'download': 'config.tar.bz2',
                    'text': "click"
                }).hide().appendTo("body")[0].click();
                URL.revokeObjectURL(url);
            }
            $('#button-save').attr("disabled", false);
        };
        xhr.send();
    }

    function loadConfig() {
        $('#button-load').attr("disabled", true);
        var fileSelect = document.getElementById('button-file');
        var files = fileSelect.files;
        var formData = new FormData();

        for (var i = 0; i < files.length; i++) {
            var file = files[i];
            formData.append('files[]', file, file.name);
        }

        var xhr = new XMLHttpRequest();
        xhr.open('POST', 'cgi-bin/load.sh', true);
        xhr.onload = function() {
            if (xhr.status === 200) {
                $('#button-load').attr("disabled", false);
            }
            var myText = xhr.response;
            $('#text-load').text(myText);
        };
        xhr.send(formData);
    }

    function rebootCamera() {
        var confirmation = confirm("Are you sure you want to reboot?");
        if (confirmation) {
            $('#button-reboot').attr("disabled", true);
            $.ajax({
                type: "GET",
                url: 'cgi-bin/reboot.sh',
                dataType: "json",
                error: function(response) {
                    console.log('error', response);
                    $('#button-reboot').attr("disabled", false);
                },
                success: function(data) {
                    setRebootStatus("Camera is rebooting.");
                    waitForBoot();
                }
            });
        }
    }

    function waitForBoot() {
        setInterval(function() {
            $.ajax({
                url: 'index.html',
                cache: false,
                success: function(data) {
                    setRebootStatus("Camera is back online, redirecting to home.");
                    $('#button-reboot').attr("disabled", false);
                    window.location.href = "index.html";
                },
                error: function(data) {
                    setRebootStatus("Waiting for the camera to come back online.");
                },
                timeout: 3000,
            });
        }, 5000);
    }

    function resetCamera() {
        var confirmation = confirm("Are you sure you want to reset?");
        if (confirmation) {
            $('#button-reset').attr("disabled", true);
            $.ajax({
                type: "GET",
                url: 'cgi-bin/reset.sh',
                dataType: "json",
                error: function(response) {
                    console.log('error', response);
                },
                success: function(data) {
                    setResetStatus("Reset completed, reboot your camera.");
                },
                complete: function() {
                    $('#button-reset').attr("disabled", false);
                }
            });
        }
    }

    // The camera reboots twice (once to swap the folder, once to start the
    // new firmware), so wait for it to answer and then go home.
    function waitForUpgrade() {
        var seenOffline = false;
        setInterval(function() {
            $.ajax({
                url: 'index.html',
                cache: false,
                success: function(data) {
                    if (seenOffline) {
                        setFwStatus("Camera is back online, redirecting to home.");
                        window.location.href = "index.html";
                    }
                },
                error: function(data) {
                    seenOffline = true;
                    setFwStatus("Installing: waiting for the camera to come back online...");
                },
                timeout: 3000,
            });
        }, 5000);
    }

    function setRebootStatus(text) {
        $('input[type="text"][data-key="STATUS"]').prop('value', text);
    }

    function setResetStatus(text) {
        $('input[type="text"][data-key="RESET"]').prop('value', text);
    }

    function setFwStatus(text) {
        $('input[type="text"][data-key="FW"]').prop('value', text);
    }

    function getFwStatus() {
        $.ajax({
            type: "GET",
            url: 'cgi-bin/status.json',
            dataType: "json",
            error: function(response) {
                console.log('error', response);
                setFwStatus("Error getting fw info");
            },
            success: function(data) {
                setFwStatus("Installed firmware: " + data.fw_version);
            }
        });
    }

    return {
        init: init
    };

})(jQuery);
