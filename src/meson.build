plug_files = files(
    'AccountsModel.vala',
    'GoaAccounts.vala',
    'Dialogs/CaldavDialog.vala',
    'Dialogs/Imap/CamelSession.vala',
    'Dialogs/Imap/ImapDialog.vala',
    'Dialogs/Imap/ImapLoginPage.vala',
    'MainView.vala',
    'Plug.vala',
    'Widgets/AccountMenuItem.vala',
    'Widgets' / 'FinalizePage.vala',
    'Widgets' / 'PagedDialog.vala',
    'Widgets/ValidationMessage.vala'
)

switchboard_plugsdir = switchboard_dep.get_pkgconfig_variable('plugsdir', define_variable: ['libdir', libdir])

plug_deps = [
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
        ecal_vapi
    ]

shared_module(
    meson.project_name(),
    gresource,
    plug_files,
    config_file,
    dependencies: plug_deps,
    install: true,
    install_dir : join_paths(switchboard_plugsdir, 'network')
)
