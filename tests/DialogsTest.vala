/* The account dialogs filled in and driven, up to where they would talk to a server */

delegate bool Condition ();

void wait_for (owned Condition done) {
    var until = get_monotonic_time () + 10 * TimeSpan.SECOND;
    while (!done ()) {
        assert (get_monotonic_time () < until);
        if (!MainContext.default ().iteration (false)) {
            Thread.usleep (1000);
        }
    }
}

void walk (Gtk.Widget widget, Type type, GenericArray<Gtk.Widget> found) {
    if (widget.get_type ().is_a (type)) {
        found.add (widget);
    }
    for (var child = widget.get_first_child (); child != null; child = child.get_next_sibling ()) {
        walk (child, type, found);
    }
}

GenericArray<Gtk.Widget> find_all (Gtk.Widget root, Type type) {
    var found = new GenericArray<Gtk.Widget> ();
    walk (root, type, found);
    return found;
}

Gtk.Label? find_label (Gtk.Widget root, string text, int nth = 0) {
    var labels = find_all (root, typeof (Gtk.Label));
    for (var i = 0; i < labels.length; i++) {
        if (((Gtk.Label) labels[i]).label == text && nth-- == 0) {
            return (Gtk.Label) labels[i];
        }
    }
    return null;
}

/* The field a heading or label names */
Gtk.Widget field (Gtk.Widget root, string label, int nth = 0) {
    var headers = find_all (root, typeof (Granite.HeaderLabel));
    var seen = nth;
    for (var i = 0; i < headers.length; i++) {
        var header = (Granite.HeaderLabel) headers[i];
        if (header.label == label && seen-- == 0) {
            return header.mnemonic_widget;
        }
    }
    var found = find_label (root, label, nth);
    assert (found != null);
    return found.mnemonic_widget;
}

void type_into (Gtk.Widget root, string label, string text, int nth = 0) {
    ((Gtk.Editable) field (root, label, nth)).text = text;
}

string text_of (Gtk.Widget root, string label, int nth = 0) {
    return ((Gtk.Editable) field (root, label, nth)).text;
}

Gtk.Button button (Gtk.Widget root, string label) {
    var buttons = find_all (root, typeof (Gtk.Button));
    for (var i = 0; i < buttons.length; i++) {
        if (((Gtk.Button) buttons[i]).label == label) {
            return (Gtk.Button) buttons[i];
        }
    }
    assert_not_reached ();
}

void test_caldav_form () {
    var dialog = new OnlineAccounts.CaldavDialog ();
    dialog.present ();
    var login = button (dialog, "Log In");
    var warning = find_label (dialog, "Invalid URL");
    var revealer = (Gtk.Revealer) warning.get_parent ();
    assert (!login.sensitive);

    type_into (dialog, "Server URL", "ftp://example.test");
    type_into (dialog, "User Name", "kim");
    assert (revealer.reveal_child);
    assert (!login.sensitive);

    type_into (dialog, "Server URL", "not a url");
    assert (revealer.reveal_child);

    type_into (dialog, "Server URL", "https://dav.example.test/");
    assert (!revealer.reveal_child);
    assert (login.sensitive);

    type_into (dialog, "User Name", "");
    assert (!login.sensitive);
    type_into (dialog, "Server URL", "");
    assert (!revealer.reveal_child);
    dialog.destroy ();
}

/* Nothing listens on the port, so discovery fails and the dialog says so, without saving anything */
void test_caldav_unreachable () {
    var dialog = new OnlineAccounts.CaldavDialog ();
    dialog.present ();
    type_into (dialog, "Server URL", "http://127.0.0.1:1/dav");
    type_into (dialog, "User Name", "kim");
    button (dialog, "Log In").clicked ();
    // The user name is offered as the account's name
    assert (text_of (dialog, "Account Display Name") == "kim");
    wait_for (() => find_label (dialog, "Could not fetch calendars") != null);
    assert (!button (dialog, "Save").sensitive);
    button (dialog, "Back").clicked ();
    dialog.destroy ();
}

void test_imap_login_page () {
    var dialog = new OnlineAccounts.ImapDialog ();
    dialog.present ();
    var next = button (dialog, "Next");
    assert (!next.sensitive);

    type_into (dialog, "Real Name", "Kim Example");
    type_into (dialog, "Email", "kim");
    type_into (dialog, "Password", "secret");
    // Not an address
    assert (!next.sensitive);
    type_into (dialog, "Email", "kim@example.test");
    assert (next.sensitive);
    assert (text_of (dialog, "Account Display Name") == "kim@example.test");

    type_into (dialog, "Password", "");
    assert (!next.sensitive);
    type_into (dialog, "Password", "secret");
    type_into (dialog, "Real Name", "");
    assert (!next.sensitive);
    dialog.destroy ();
}

void test_imap_server_page () {
    var dialog = new OnlineAccounts.ImapDialog ();
    dialog.present ();
    type_into (dialog, "Real Name", "Kim Example");
    type_into (dialog, "Email", "kim@example.test");
    type_into (dialog, "Password", "secret");
    button (dialog, "Next").clicked ();

    // Guessed from the address
    wait_for (() => find_label (dialog, "Server URL:") != null);
    assert (text_of (dialog, "Server URL:") == "imap.example.test");
    assert (text_of (dialog, "Server URL:", 1) == "smtp.example.test");
    assert (text_of (dialog, "Username:") == "kim@example.test");
    var save = button (dialog, "Log In");
    assert (save.sensitive);

    // The port follows the encryption chosen
    var imap_port = (Gtk.SpinButton) field (dialog, "Port:");
    var smtp_port = (Gtk.SpinButton) field (dialog, "Port:", 1);
    var imap_encryption = (Gtk.ComboBoxText) field (dialog, "Encryption:");
    var smtp_encryption = (Gtk.ComboBoxText) field (dialog, "Encryption:", 1);
    assert (imap_port.value == 993 && smtp_port.value == 587);
    imap_encryption.active = 2;
    assert (imap_port.value == 143);
    imap_encryption.active = 1;
    assert (imap_port.value == 993);
    imap_encryption.active = 0;
    assert (imap_port.value == 143);
    smtp_encryption.active = 1;
    assert (smtp_port.value == 465);
    smtp_encryption.active = 0;
    assert (smtp_port.value == 25);
    smtp_encryption.active = 2;
    assert (smtp_port.value == 587);

    // Separate SMTP credentials appear only when asked for
    var checks = find_all (dialog, typeof (Gtk.CheckButton));
    var none = (Gtk.CheckButton) checks[0];
    var same = (Gtk.CheckButton) checks[1];
    var revealer = (Gtk.Revealer) field (dialog, "Username:", 1).get_ancestor (typeof (Gtk.Revealer));
    assert (same.active && !revealer.reveal_child);
    type_into (dialog, "Username:", "other");
    assert (text_of (dialog, "Username:", 1) == "other");
    same.active = false;
    assert (revealer.reveal_child);
    type_into (dialog, "Username:", "again");
    assert (text_of (dialog, "Username:", 1) == "other");
    none.active = true;
    assert (!revealer.reveal_child && !same.sensitive);
    none.active = false;
    assert (revealer.reveal_child && same.sensitive);

    // Too short to be a server
    type_into (dialog, "Server URL:", "a");
    assert (!save.sensitive);
    dialog.destroy ();
}

void test_finalize_page () {
    var dialog = new OnlineAccounts.PagedDialog ();
    dialog.present ();
    var cancellable = new Cancellable ();
    var page = new OnlineAccounts.FinalizePage (new ThemedIcon ("x-office-calendar"), cancellable);
    dialog.push_page (page);

    page.show_error ("The server said no");
    assert (find_label (dialog, "Could not save the account") != null);
    assert (find_label (dialog, "The server said no") != null);
    assert (button (dialog, "Back").visible);

    page.show_success ();
    assert (find_label (dialog, "Ready to go") != null);
    assert (!button (dialog, "Back").visible);
    assert (dialog.default_widget == button (dialog, "Close"));

    var closed = false;
    dialog.close_request.connect (() => {
        closed = true;
        return false;
    });
    button (dialog, "Close").clicked ();
    assert (closed && cancellable.is_cancelled ());
}

/* Both dialogs refuse to edit a source that is not their kind of account */
void test_wrong_source () {
    E.Source source;
    try {
        source = new E.Source (null, null);
    } catch (Error e) {
        error (e.message);
    }
    int refused = 0;
    var caldav = new OnlineAccounts.CaldavDialog ();
    caldav.load_configuration.begin (source, null, (obj, res) => {
        try {
            caldav.load_configuration.end (res);
        } catch (Error e) {
            assert ("CalDAV" in e.message);
            refused++;
        }
    });
    var imap = new OnlineAccounts.ImapDialog ();
    imap.load_configuration.begin (source, null, (obj, res) => {
        try {
            imap.load_configuration.end (res);
        } catch (Error e) {
            assert ("mail account" in e.message);
            refused++;
        }
    });
    wait_for (() => refused == 2);
    caldav.destroy ();
    imap.destroy ();
}

void test_goa () {
    E.Source source;
    try {
        source = new E.Source (null, null);
    } catch (Error e) {
        error (e.message);
    }
    assert (!OnlineAccounts.GoaAccounts.is_goa_source (source));
    source.get_extension (E.SOURCE_EXTENSION_GOA);
    assert (OnlineAccounts.GoaAccounts.is_goa_source (source));

    var refused = false;
    var parent = new Gtk.Window ();
    OnlineAccounts.GoaAccounts.get_default ().add_account.begin ("no-such-provider", parent, (obj, res) => {
        try {
            OnlineAccounts.GoaAccounts.get_default ().add_account.end (res);
        } catch (Error e) {
            assert (e is IOError.NOT_SUPPORTED);
            refused = true;
        }
    });
    wait_for (() => refused);
    parent.destroy ();
}

public int main (string[] args) {
    // The person's own accounts and keyring are not looked at
    Environment.set_variable ("GSETTINGS_BACKEND", "memory", true);
    Environment.set_variable ("GDK_DEBUG", "no-portals", true);
    Environment.set_variable ("ADW_DISABLE_PORTAL", "1", true);
    Test.init (ref args);
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);
    if (!Gtk.init_check ()) {
        return 77;
    }
    Adw.init ();
    Granite.init ();
    Test.add_func ("/caldav/form", test_caldav_form);
    Test.add_func ("/caldav/unreachable", test_caldav_unreachable);
    Test.add_func ("/imap/login-page", test_imap_login_page);
    Test.add_func ("/imap/server-page", test_imap_server_page);
    Test.add_func ("/finalize/page", test_finalize_page);
    Test.add_func ("/sources/wrong-kind", test_wrong_source);
    Test.add_func ("/goa/sources", test_goa);
    return Test.run ();
}
