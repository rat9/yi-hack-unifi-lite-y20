var APP = APP || {};

APP.snapshot = (function ($) {

    // unifi-lite: load the snapshot as a plain JPEG (no base64 round trip).
    // The resolution follows the "Force low resolution snapshot" setting
    // (on by default): imggrabber switches to low res when it is set. If the
    // grab fails, show a message instead of a broken image.

    function init() {
        $(document).on("click", '#button-snap-refresh', function(e) {
            loadSnapshot();
        });
        loadSnapshot();
    }

    function loadSnapshot() {
        var image = document.getElementById('imgSnap');
        var status = $('#snap-status');
        status.text("Taking snapshot...");
        $('#button-snap-refresh').attr("disabled", true);
        image.onload = function() {
            status.text(image.naturalWidth + " x " + image.naturalHeight);
            image.style.width = '100%';
            $('#button-snap-refresh').attr("disabled", false);
        };
        image.onerror = function() {
            image.onerror = null;
            image.src = 'images/loading.gif';
            status.text("The camera could not take a snapshot. Check that Snapshot is enabled in Configurations; " +
                "if Force low resolution snapshot is off, turn it on (high resolution needs more memory than this camera has free).");
            $('#button-snap-refresh').attr("disabled", false);
        };
        image.src = 'cgi-bin/snapshot.sh?res=high&watermark=no&t=' + new Date().getTime();
    }

    return {
        init: init
    };

})(jQuery);
