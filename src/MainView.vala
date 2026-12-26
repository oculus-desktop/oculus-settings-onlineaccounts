/*
* Copyright 2020 elementary, Inc. (https://elementary.io)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 3 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*
*/

public class OnlineAccounts.MainView : Switchboard.SettingsPage {
    private static AccountsModel accountsmodel;

    public MainView () {
        Object (
            icon: new ThemedIcon ("com.oculusdesktop.settings.onlineaccounts"),
            title: _("Online Accounts"),
            description: _("Connect accounts so apps can use their mail, calendars, tasks and contacts.")
        );
    }

    static construct {
        accountsmodel = new AccountsModel ();
    }

    construct {
        var welcome = new Granite.Placeholder (_("Connect Your Online Accounts")) {
            description = _("Connect online accounts by clicking the icon in the toolbar below.")
        };

        var listbox = new Gtk.ListBox ();
        listbox.bind_model (accountsmodel.accounts_liststore, create_account_row);
        listbox.set_placeholder (welcome);

        var scroll = new Gtk.ScrolledWindow () {
            hscrollbar_policy = Gtk.PolicyType.NEVER,
            hexpand = true,
            vexpand = true,
            child = listbox
        };

        var oculus_menuitem = new AccountMenuItem (
            "onlineaccounts-oculus",
            _("Oculus Desktop"),
            _("Sign in to apps with your account")
        );

        var caldav_menuitem = new AccountMenuItem (
            "x-office-calendar",
            _("CalDAV"),
            _("Calendars and Tasks")
        );

        var imap_menuitem = new AccountMenuItem (
            "onlineaccounts-mail",
            _("IMAP"),
            _("Mail")
        );

        var google_menuitem = new AccountMenuItem (
            "onlineaccounts-google",
            _("Google"),
            _("Mail, Calendars, Tasks and Contacts")
        );

        var microsoft_menuitem = new AccountMenuItem (
            "onlineaccounts-microsoft",
            _("Microsoft"),
            _("Mail, Calendars, Tasks and Contacts")
        );

        var add_acount_box = new Gtk.Box (VERTICAL, 0) {
            margin_top = 3,
            margin_bottom = 3
        };
        add_acount_box.append (oculus_menuitem);
        add_acount_box.append (google_menuitem);
        add_acount_box.append (microsoft_menuitem);
        add_acount_box.append (caldav_menuitem);
        add_acount_box.append (imap_menuitem);

        var add_account_popover = new Gtk.Popover () {
            child = add_acount_box
        };

        var add_button_content = new Gtk.Box (HORIZONTAL, 3);
        add_button_content.append (new Gtk.Image.from_icon_name ("list-add-symbolic"));
        add_button_content.append (new Gtk.Label (_("Add Account…")));

        var add_button = new Gtk.MenuButton () {
            popover = add_account_popover,
            direction = UP,
            has_frame = false,
            child = add_button_content,
            margin_top = 3
        };
        add_button.add_css_class (Granite.STYLE_CLASS_FLAT);

        var action_bar = new Gtk.ActionBar ();
        action_bar.add_css_class (Granite.STYLE_CLASS_FLAT);
        action_bar.pack_start (add_button);

        var grid = new Gtk.Grid ();
        grid.attach (scroll, 0, 0);
        grid.attach (action_bar, 0, 1);

        var frame = new Gtk.Frame (null) {
            child = grid
        };

        child = frame;

        oculus_menuitem.clicked.connect (() => {
            add_account_popover.popdown ();
            add_goa_account.begin (GoaAccounts.OCULUS);
        });

        google_menuitem.clicked.connect (() => {
            add_account_popover.popdown ();
            add_goa_account.begin (GoaAccounts.GOOGLE);
        });

        microsoft_menuitem.clicked.connect (() => {
            add_account_popover.popdown ();
            add_goa_account.begin (GoaAccounts.MICROSOFT);
        });

        caldav_menuitem.clicked.connect (() => {
            add_account_popover.popdown ();
            var caldav_dialog = new CaldavDialog () {
                transient_for = (Gtk.Window) get_root ()
            };
            caldav_dialog.present ();
        });

        imap_menuitem.clicked.connect (() => {
            add_account_popover.popdown ();
            var imap_dialog = new ImapDialog () {
                transient_for = (Gtk.Window) get_root ()
            };
            imap_dialog.present ();
        });
    }

    private async void add_goa_account (string provider_type) {
        try {
            yield GoaAccounts.get_default ().add_account (provider_type, (Gtk.Widget) get_root ());
        } catch (Error e) {
            show_error (_("Could not add account"), _("There was an unexpected error while adding the account."), "onlineaccounts", e.message);
        }
    }

    private void show_error (string title, string description, string icon_name, string details) {
        var error_dialog = new Granite.MessageDialog (
            title,
            description,
            new ThemedIcon.with_default_fallbacks (icon_name),
            Gtk.ButtonsType.CLOSE
        ) {
            badge_icon = new ThemedIcon ("dialog-error"),
            transient_for = (Gtk.Window) get_root ()
        };
        error_dialog.show_error_details (details);
        error_dialog.response.connect (error_dialog.destroy);
        error_dialog.present ();
    }

    private Gtk.Widget create_oculus_row (Goa.Object object) {
        var account = object.account;
        var name = account.presentation_identity;

        var image = new Gtk.Image.from_icon_name ("onlineaccounts-oculus") {
            use_fallback = true
        };
        image.add_css_class (Granite.STYLE_CLASS_LARGE_ICONS);

        var label = new Gtk.Label (name) {
            halign = Gtk.Align.START,
            hexpand = true
        };
        label.add_css_class (Granite.STYLE_CLASS_H3_LABEL);

        var edit_button = new Gtk.Button.from_icon_name ("document-edit-symbolic") {
            tooltip_text = _("Edit this account")
        };
        edit_button.add_css_class (Granite.STYLE_CLASS_FLAT);

        var remove_button = new Gtk.Button.from_icon_name ("edit-delete-symbolic") {
            tooltip_text = _("Remove this account")
        };
        remove_button.add_css_class (Granite.STYLE_CLASS_FLAT);

        var grid = new Gtk.Grid () {
            column_spacing = 6,
            margin_top = 6,
            margin_bottom = 6,
            margin_start = 6,
            margin_end = 6
        };
        grid.attach (image, 0, 0);
        grid.attach (label, 1, 0);
        grid.attach (edit_button, 2, 0);
        grid.attach (remove_button, 3, 0);

        edit_button.clicked.connect (() => {
            GoaAccounts.get_default ().show_object.begin (object, (Gtk.Widget) get_root (), (obj, res) => {
                try {
                    GoaAccounts.get_default ().show_object.end (res);
                } catch (Error e) {
                    show_error (_("Edit account failed"), _("There was an unexpected error while reading the configuration of '%s'.").printf (name), "onlineaccounts-oculus", e.message);
                }
            });
        });

        remove_button.clicked.connect (() => {
            confirm_removal (name, "onlineaccounts-oculus", () => {
                account.call_remove.begin (null, (obj, res) => {
                    try {
                        account.call_remove.end (res);
                    } catch (Error e) {
                        show_error (_("Remove account failed"), _("There was an unexpected error while removing “%s”.").printf (name), "onlineaccounts-oculus", e.message);
                    }
                });
            });
        });

        return grid;
    }

    private delegate void Remove ();

    private void confirm_removal (string name, string icon_name, owned Remove remove) {
        var message_dialog = new Granite.MessageDialog (
            _("Remove “%s” from this device").printf (name),
            _("This account will be removed and no longer appear in any apps on this device."),
            new ThemedIcon.with_default_fallbacks (icon_name),
            Gtk.ButtonsType.CANCEL
        ) {
            badge_icon = new ThemedIcon ("edit-delete"),
            transient_for = (Gtk.Window) get_root ()
        };

        var accept_button = (Gtk.Button) message_dialog.add_button (_("Remove Account"), Gtk.ResponseType.ACCEPT);
        accept_button.add_css_class (Granite.STYLE_CLASS_DESTRUCTIVE_ACTION);

        message_dialog.response.connect ((res) => {
            if (res == Gtk.ResponseType.ACCEPT) {
                remove ();
            }
            message_dialog.destroy ();
        });

        message_dialog.present ();
    }

    private Gtk.Widget create_account_row (GLib.Object object) {
        if (object is Goa.Object) {
            return create_oculus_row ((Goa.Object) object);
        }

        var e_source = (E.Source) object;

        var icon_name = "com.oculusdesktop.settings.onlineaccounts";
        if (e_source.has_extension (E.SOURCE_EXTENSION_TASK_LIST)) {
            icon_name = "onlineaccounts-tasks";
        } else if (e_source.has_extension (E.SOURCE_EXTENSION_CALENDAR)) {
            icon_name = "x-office-calendar";
        } else if (e_source.has_extension (E.SOURCE_EXTENSION_MAIL_ACCOUNT)) {
            icon_name = "onlineaccounts-mail";
        } else if (e_source.has_extension (E.SOURCE_EXTENSION_COLLECTION)) {
            unowned var collection_source = (E.SourceCollection) e_source.get_extension (E.SOURCE_EXTENSION_COLLECTION);
            icon_name = "onlineaccounts-%s".printf (collection_source.backend_name);
        }

        var is_goa = GoaAccounts.is_goa_source (e_source);

        var label = new Gtk.Label (e_source.display_name) {
            halign = Gtk.Align.START,
            hexpand = true
        };
        label.add_css_class (Granite.STYLE_CLASS_H3_LABEL);

        var image = new Gtk.Image.from_icon_name (icon_name) {
            use_fallback = true
        };

        if (is_goa) {
            // Pick the provider icon (Google, Microsoft…) rather than the generic EDS backend name
            GoaAccounts.get_default ().get_provider_type.begin (e_source, (obj, res) => {
                var provider_type = GoaAccounts.get_default ().get_provider_type.end (res);
                if (provider_type == GoaAccounts.GOOGLE) {
                    image.icon_name = "onlineaccounts-google";
                } else if (provider_type == GoaAccounts.MICROSOFT || provider_type == "windows_live" || provider_type == "exchange") {
                    image.icon_name = "onlineaccounts-microsoft";
                }
            });
        }
        image.add_css_class (Granite.STYLE_CLASS_LARGE_ICONS);

        var remove_button = new Gtk.Button.from_icon_name ("edit-delete-symbolic") {
            tooltip_text = _("Remove this account")
        };
        remove_button.add_css_class (Granite.STYLE_CLASS_FLAT);

        Gtk.Button? edit_button = null;
        if (
            is_goa ||
            e_source.has_extension (E.SOURCE_EXTENSION_MAIL_ACCOUNT) ||
            (
                e_source.has_extension (E.SOURCE_EXTENSION_COLLECTION) &&
                "webdav" == ((E.SourceCollection) e_source.get_extension (E.SOURCE_EXTENSION_COLLECTION)).backend_name
            )
        ) {
            edit_button = new Gtk.Button.from_icon_name ("document-edit-symbolic") {
                tooltip_text = _("Edit this account")
            };
            edit_button.add_css_class (Granite.STYLE_CLASS_FLAT);
        }

        var grid = new Gtk.Grid () {
            column_spacing = 6,
            margin_top = 6,
            margin_bottom = 6,
            margin_start = 6,
            margin_end = 6
        };

        grid.attach (image, 0, 0);
        grid.attach (label, 1, 0);
        if (edit_button != null) {
            grid.attach (edit_button, 2, 0);
            grid.attach (remove_button, 3, 0);

        } else {
            grid.attach (remove_button, 2, 0);
        }

        remove_button.clicked.connect (() => {
            confirm_removal (e_source.display_name, icon_name, () => {
                if (is_goa) {
                    GoaAccounts.get_default ().remove_account.begin (e_source, (obj, res) => {
                        try {
                            GoaAccounts.get_default ().remove_account.end (res);
                        } catch (Error e) {
                            show_error (_("Remove account failed"), _("There was an unexpected error while removing “%s”.").printf (e_source.display_name), icon_name, e.message);
                        }
                    });
                } else {
                    e_source.remove.begin (null);
                }
            });
        });

        if (edit_button != null) {
            edit_button.clicked.connect (() => {
                if (is_goa) {
                    GoaAccounts.get_default ().show_account.begin (e_source, (Gtk.Widget) get_root (), (obj, res) => {
                        try {
                            GoaAccounts.get_default ().show_account.end (res);
                        } catch (Error e) {
                            show_error (_("Edit account failed"), _("There was an unexpected error while reading the configuration of '%s'.").printf (e_source.display_name), icon_name, e.message);
                        }
                    });
                } else if (e_source.has_extension (E.SOURCE_EXTENSION_MAIL_ACCOUNT)) {
                    var imap_dialog = new ImapDialog () {
                        transient_for = (Gtk.Window) get_root ()
                    };

                    imap_dialog.load_configuration.begin (e_source, null, (obj, res) => {
                        try {
                            imap_dialog.load_configuration.end (res);
                            imap_dialog.present ();
                        } catch (Error e) {
                            var error_dialog = new Granite.MessageDialog (
                                _("Edit account failed"),
                                _("There was an unexpected error while reading the configuration of '%s'.").printf (e_source.display_name),
                                new ThemedIcon.with_default_fallbacks (icon_name),
                                Gtk.ButtonsType.CLOSE
                            ) {
                                badge_icon = new ThemedIcon ("dialog-error"),
                                transient_for = (Gtk.Window) get_root ()
                            };
                            error_dialog.show_error_details (e.message);
                            error_dialog.response.connect (error_dialog.destroy);
                            error_dialog.present ();
                        }
                    });

                } else if (e_source.has_extension (E.SOURCE_EXTENSION_COLLECTION)) {
                    unowned var collection_extension = (E.SourceCollection) e_source.get_extension (E.SOURCE_EXTENSION_COLLECTION);

                    if ("webdav" == collection_extension.backend_name) {
                        var caldav_dialog = new CaldavDialog () {
                            transient_for = (Gtk.Window) get_root ()
                        };

                        caldav_dialog.load_configuration.begin (e_source, null, (obj, res) => {
                            try {
                                caldav_dialog.load_configuration.end (res);
                                caldav_dialog.present ();
                            } catch (Error e) {
                                var error_dialog = new Granite.MessageDialog (
                                    _("Edit account failed"),
                                    _("There was an unexpected error while reading the configuration of '%s'.").printf (e_source.display_name),
                                    new ThemedIcon.with_default_fallbacks (icon_name),
                                    Gtk.ButtonsType.CLOSE
                                ) {
                                    badge_icon = new ThemedIcon ("dialog-error"),
                                    transient_for = (Gtk.Window) get_root ()
                                };
                                error_dialog.show_error_details (e.message);
                                error_dialog.response.connect (error_dialog.destroy);
                                error_dialog.present ();
                            }
                        });
                    }
                }
            });
        }

        return grid;
    }
}
