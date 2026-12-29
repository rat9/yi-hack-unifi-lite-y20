var APP = APP || {};

APP.status = (function ($) {

    var timeoutVar;
    var firstReading = true;
    var lastCpu = null;

    function init() {
        firstReading = true;
        lastCpu = null;
        updateLinks();
        updateStatusPage();
    }

    function updateLinks() {
        $.ajax({
            type: "GET",
            url: 'cgi-bin/links.sh',
            dataType: "json",
            success: function(data) {
                for (let key in data) {
                    var aTag = $('<a>', {href: data[key]});
                    aTag.text(data[key]);
                    $('#td_' + key).text('').append(aTag);
                    $('#tr_' + key).show();
                }
            },
            error: function(response) {
                console.log('error', response);
            }
        });
    }

    function updateStatusPage() {
        $.ajax({
            type: "GET",
            url: 'cgi-bin/status.json',
            dataType: "json",
            success: function(data) {
                for (let key in data) {
                    if (key != "wlan_essid" && key != "uptime" && key != "total_memory" && key != "free_memory" && key != "wlan_strength" && key != "connections") {
                        $('#' + key).text(data[key]);
                    }
                }

                $('#wlan_essid').html($('<span>').text(data.wlan_essid).html() + "<input class=\"button-primary\" type=\"button\" id=\"button-wifi-edit\" value=\"Edit\" style=\"margin-left:40px;\" onclick=\"window.location.href='?page=wifi'\"/>");
                updateDashboard(data);
            },
            error: function(response) {
                console.log('error', response);
            },
            complete: function () {
                clearTimeout(timeoutVar);
                // the processor tile needs two readings: take the second one soon
                timeoutVar = setTimeout(updateStatusPage, firstReading ? 5000 : 30000);
                firstReading = false;
            }
        });
    }

    // unifi-lite: dashboard tiles at the top of the Status page
    function setTile(tile, state) {
        $('#' + tile).removeClass('ok warn bad').addClass(state);
    }

    function setService(tile, value, running) {
        $('#' + value).text(running ? "Running" : "Stopped");
        setTile(tile, running ? 'ok' : 'bad');
    }

    function setBar(bar, percent) {
        percent = Math.max(0, Math.min(100, percent));
        $('#' + bar).css('width', percent + '%');
    }

    function formatSize(kb) {
        if (kb >= 1048576) return (kb / 1048576).toFixed(1) + " GB";
        if (kb >= 1024) return (kb / 1024).toFixed(1) + " MB";
        return kb + " KB";
    }

    function formatUptime(seconds) {
        var d = Math.floor(seconds / 86400);
        var h = Math.floor((seconds % 86400) / 3600);
        var m = Math.floor((seconds % 3600) / 60);
        if (d > 0) return d + "d " + h + "h";
        if (h > 0) return h + "h " + m + "m";
        return m + "m";
    }

    // unifi-lite: camera picture and name at the top of the Status page.
    // Keyed by /home/app/.camver. Models without a picture show the text only.
    var CAMERAS = {
        yi_home_1080p: { name: "Yi 1080p Home", img: "images/cam_yi_home_1080p.png" }
    };

    function updateCamera(data) {
        var cam = CAMERAS[data.model_suffix];
        $('#cam_name').text(data.hostname || "Camera");
        $('#cam_model').text(cam ? cam.name : (data.model_suffix || ""));
        $('#cam_meta').text("UniFi-Lite " + (data.fw_version || "") + " · " + (data.local_ip || ""));
        if (cam && cam.img && $('#cam_img').attr('src') != cam.img) {
            $('#cam_img').attr('src', cam.img).show();
        }
    }

    // unifi-lite: every open TCP connection, grouped by service and address.
    // UniFi Protect usually holds one or two RTSP connections; the Web / ONVIF
    // rows include this browser while the page refreshes.
    var SERVICE_ORDER = ["RTSP", "Web / ONVIF", "SSH", "FTP", "Telnet", "Outgoing"];

    function updateConnections(list) {
        var body = $('#conn_body');
        body.empty();
        if (!$.isArray(list) || list.length == 0) {
            body.append($('<tr>').append($('<td colspan="3">').text("No connections right now")));
            return;
        }
        var groups = {};
        var keys = [];
        $.each(list, function(i, c) {
            var key = c.service + "|" + c.ip;
            if (!groups[key]) {
                groups[key] = { service: c.service, ip: c.ip, count: 0 };
                keys.push(key);
            }
            groups[key].count++;
        });
        keys.sort(function(a, b) {
            var ga = groups[a], gb = groups[b];
            var oa = SERVICE_ORDER.indexOf(ga.service), ob = SERVICE_ORDER.indexOf(gb.service);
            if (oa != ob) return oa - ob;
            return ga.ip < gb.ip ? -1 : (ga.ip > gb.ip ? 1 : 0);
        });
        $.each(keys, function(i, key) {
            var g = groups[key];
            body.append($('<tr>')
                .append($('<td>').text(g.service))
                .append($('<td>').text(g.ip))
                .append($('<td>').text(g.count)));
        });
    }

    // Share of the time the processor was busy between two readings. The load
    // average is not shown: a camera kernel task that only waits keeps it high.
    function updateProcessor(data) {
        var total = parseInt(data.cpu_total);
        var idle = parseInt(data.cpu_idle);
        if (isNaN(total) || isNaN(idle)) return;
        if (lastCpu && total > lastCpu.total) {
            var busy = Math.round(100 - (idle - lastCpu.idle) * 100 / (total - lastCpu.total));
            busy = Math.max(0, Math.min(100, busy));
            $('#st_cpu').text(busy + " %");
            $('#st_cpu_sub').text("Since the last refresh");
            setBar('bar_cpu', busy);
            setTile('tile_cpu', busy >= 95 ? 'warn' : 'ok');
        }
        lastCpu = { total: total, idle: idle };
    }

    function updateDashboard(data) {
        updateConnections(data.connections);

        var clients = parseInt(data.rtsp_clients) || 0;
        setService('tile_rtsp', 'st_rtsp', data.rtsp_running == "yes");
        $('#st_rtsp_clients').text(clients + (clients == 1 ? " client connected" : " clients connected"));

        setService('tile_onvif', 'st_onvif', data.onvif_events == "yes");
        setService('tile_wsdd', 'st_wsdd', data.onvif_wsdd == "yes");

        var motion = data.motion_now == "yes";
        $('#st_motion').text(motion ? "Detected" : "Idle");
        setTile('tile_motion', motion ? 'warn' : 'ok');

        updateCamera(data);

        var up = parseInt(data.uptime) || 0;
        $('#st_uptime').text(formatUptime(up));
        setTile('tile_uptime', up < 600 ? 'warn' : 'ok');

        updateProcessor(data);

        // v5 already reports the Wi-Fi strength as a percentage
        var wifi = parseInt(data.wlan_strength);
        if (isNaN(wifi) || !data.wlan_dbm) {
            $('#st_wifi').text("No signal");
            $('#st_wifi_dbm').text("");
            setBar('bar_wifi', 0);
            setTile('tile_wifi', 'bad');
        } else {
            wifi = Math.min(wifi, 100);
            $('#st_wifi').text(wifi + " %");
            $('#st_wifi_dbm').text(data.wlan_dbm + " dBm");
            setBar('bar_wifi', wifi);
            setTile('tile_wifi', wifi >= 60 ? 'ok' : (wifi >= 35 ? 'warn' : 'bad'));
        }

        // The camera has about 30 MB of RAM, so the limits are lower than on
        // the Allwinner cameras
        var freeMem = parseInt(data.free_memory) || 0;
        var totalMem = parseInt(data.total_memory) || 0;
        $('#st_mem').text(formatSize(freeMem));
        $('#st_mem_total').text("of " + formatSize(totalMem));
        if (totalMem > 0) {
            setBar('bar_mem', freeMem * 100 / totalMem);
            setTile('tile_mem', freeMem < 2048 ? 'bad' : (freeMem < 4096 ? 'warn' : 'ok'));
        }

        var sdTotal = parseInt(data.sd_total_kb) || 0;
        var sdFree = parseInt(data.sd_free_kb) || 0;
        if (sdTotal > 0) {
            var sdPct = Math.round(sdFree * 100 / sdTotal);
            $('#st_sd').text(sdPct + " %");
            $('#st_sd_size').text(formatSize(sdFree) + " of " + formatSize(sdTotal));
            setBar('bar_sd', sdPct);
            setTile('tile_sd', sdPct < 5 ? 'bad' : (sdPct < 15 ? 'warn' : 'ok'));
        } else {
            $('#st_sd').text("N/A");
            $('#st_sd_size').text("No SD card found");
            setTile('tile_sd', 'bad');
        }

        if (data.cpu_temp) {
            var temp = parseFloat(data.cpu_temp);
            $('#st_temp').text(temp.toFixed(1) + " °C");
            setTile('tile_temp', temp >= 85 ? 'bad' : (temp >= 70 ? 'warn' : 'ok'));
            $('#tile_temp').show();
        }

        $('#st_wd_last').text(data.wd_last ? data.wd_last : "none yet");
    }

    return {
        init: init
    };

})(jQuery);
