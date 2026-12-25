# Built only for `meson test`
test_dependencies = [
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
]

if find_program('dbus-daemon', required: false).found()
test('dialogs', executable(
    'test-dialogs',
    'DialogsTest.vala',
    'Helpers.vala',
    gresource,
    plug_files,
    config_file,
    dependencies: test_dependencies,
    build_by_default: false,
), timeout: 60)
endif

# The list of accounts, over a real evolution-data-server registry that only sees a temporary home
dbus_daemon = find_program('dbus-daemon', required: false)
if dbus_daemon.found()
    accounts_test = executable(
        'test-accounts',
        'AccountsTest.vala',
        'Helpers.vala',
        gresource,
        plug_files,
        config_file,
        dependencies: test_dependencies,
        build_by_default: false,
    )
    test('accounts', accounts_test,
        timeout: 90,
    )
endif
