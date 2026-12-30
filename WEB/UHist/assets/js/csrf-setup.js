/* Send Django's CSRF token with every unsafe jQuery AJAX request (same origin only). */
(function ($) {
    function getCookie(name) {
        var m = document.cookie.match(new RegExp('(?:^|; )' + name + '=([^;]*)'));
        return m ? decodeURIComponent(m[1]) : null;
    }
    $.ajaxPrefilter(function (options, originalOptions, jqXHR) {
        var method = (options.type || 'GET').toUpperCase();
        if (!/^(GET|HEAD|OPTIONS|TRACE)$/.test(method) && !options.crossDomain) {
            var token = getCookie('csrftoken');
            if (token) { jqXHR.setRequestHeader('X-CSRFToken', token); }
        }
    });
})(jQuery);
