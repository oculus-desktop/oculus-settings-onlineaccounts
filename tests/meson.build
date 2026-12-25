# Built only for `meson test`
test('dialogs', executable(
    'test-dialogs',
    'DialogsTest.vala',
    gresource,
    plug_files,
    config_file,
    dependencies: [
        camel_dep,
        glib_dep,
        gobject_dep,
        granite_dep,
        gtk_dep,
        adw_dep,
        edataserver_dep,
        goa_dep,
        goa_backend_dep,
        goa_vapi,
        switchboard_dep,
        ecal_vapi,
    ],
    build_by_default: false,
), timeout: 60)
