/* The account dialogs filled in and driven, up to where they would talk to a server */

/* The dialog the fixture opens for a case */
Gtk.Window shown;

void set_up_caldav (void* fixture) {
    shown = new OnlineAccounts.CaldavDialog ();
    shown.present ();
}

void set_up_imap (void* fixture) {
    shown = new OnlineAccounts.ImapDialog ();
    shown.present ();
}

void tear_down (void* fixture) {
    shown.destroy ();
    shown = null;
}

void test_caldav_form () {
    var dialog = (OnlineAccounts.CaldavDialog) shown;
    var login = button (dialog, "Log In");
    var warning = find_label (dialog, "Invalid URL");
    var revealer = (Gtk.Revealer) warning.get_parent ();
    assert_false (login.sensitive);

    type_into (dialog, "Server URL", "ftp://example.test");
    type_into (dialog, "User Name", "kim");
    assert_true (revealer.reveal_child);
    assert_false (login.sensitive);

    type_into (dialog, "Server URL", "not a url");
    assert_true (revealer.reveal_child);

    type_into (dialog, "Server URL", "https://dav.example.test/");
    assert_false (revealer.reveal_child);
    assert_true (login.sensitive);

    type_into (dialog, "User Name", "");
    assert_false (login.sensitive);
    type_into (dialog, "Server URL", "");
    assert_false (revealer.reveal_child);
}

/* Nothing listens on the port, so discovery fails and the dialog says so, without saving anything */
void test_caldav_unreachable () {
    var dialog = (OnlineAccounts.CaldavDialog) shown;
    type_into (dialog, "Server URL", "http://127.0.0.1:1/dav");
    type_into (dialog, "User Name", "kim");
    button (dialog, "Log In").clicked ();
    // The user name is offered as the account's name
    assert_cmpstr (text_of (dialog, "Account Display Name"), CompareOperator.EQ, "kim");
    wait_for (() => find_label (dialog, "Could not fetch calendars") != null);
    assert_false (button (dialog, "Save").sensitive);
    button (dialog, "Back").clicked ();
}

void test_imap_login_page () {
    var dialog = (OnlineAccounts.ImapDialog) shown;
    var next = button (dialog, "Next");
    assert_false (next.sensitive);

    type_into (dialog, "Real Name", "Kim Example");
    type_into (dialog, "Email", "kim");
    type_into (dialog, "Password", "secret");
    // Not an address
    assert_false (next.sensitive);
    type_into (dialog, "Email", "kim@example.test");
    assert_true (next.sensitive);
    assert_cmpstr (text_of (dialog, "Account Display Name"), CompareOperator.EQ, "kim@example.test");

    type_into (dialog, "Password", "");
    assert_false (next.sensitive);
    type_into (dialog, "Password", "secret");
    type_into (dialog, "Real Name", "");
    assert_false (next.sensitive);
}

void test_imap_server_page () {
    var dialog = (OnlineAccounts.ImapDialog) shown;
    type_into (dialog, "Real Name", "Kim Example");
    type_into (dialog, "Email", "kim@example.test");
    type_into (dialog, "Password", "secret");
    button (dialog, "Next").clicked ();

    // Guessed from the address
    wait_for (() => find_label (dialog, "Server URL:") != null);
    assert_cmpstr (text_of (dialog, "Server URL:"), CompareOperator.EQ, "imap.example.test");
    assert_cmpstr (text_of (dialog, "Server URL:", 1), CompareOperator.EQ, "smtp.example.test");
    assert_cmpstr (text_of (dialog, "Username:"), CompareOperator.EQ, "kim@example.test");
    var save = button (dialog, "Log In");
    assert_true (save.sensitive);

    // The port follows the encryption chosen
    var imap_port = (Gtk.SpinButton) field (dialog, "Port:");
    var smtp_port = (Gtk.SpinButton) field (dialog, "Port:", 1);
    var imap_encryption = (Gtk.ComboBoxText) field (dialog, "Encryption:");
    var smtp_encryption = (Gtk.ComboBoxText) field (dialog, "Encryption:", 1);
    assert_cmpfloat (imap_port.value, CompareOperator.EQ, 993);
    assert_cmpfloat (smtp_port.value, CompareOperator.EQ, 587);
    imap_encryption.active = 2;
    assert_cmpfloat (imap_port.value, CompareOperator.EQ, 143);
    imap_encryption.active = 1;
    assert_cmpfloat (imap_port.value, CompareOperator.EQ, 993);
    imap_encryption.active = 0;
    assert_cmpfloat (imap_port.value, CompareOperator.EQ, 143);
    smtp_encryption.active = 1;
    assert_cmpfloat (smtp_port.value, CompareOperator.EQ, 465);
    smtp_encryption.active = 0;
    assert_cmpfloat (smtp_port.value, CompareOperator.EQ, 25);
    smtp_encryption.active = 2;
    assert_cmpfloat (smtp_port.value, CompareOperator.EQ, 587);

    // Separate SMTP credentials appear only when asked for
    var checks = find_all (dialog, typeof (Gtk.CheckButton));
    var none = (Gtk.CheckButton) checks[0];
    var same = (Gtk.CheckButton) checks[1];
    var revealer = (Gtk.Revealer) field (dialog, "Username:", 1).get_ancestor (typeof (Gtk.Revealer));
    assert_true (same.active);
    assert_false (revealer.reveal_child);
    type_into (dialog, "Username:", "other");
    assert_cmpstr (text_of (dialog, "Username:", 1), CompareOperator.EQ, "other");
    same.active = false;
    assert_true (revealer.reveal_child);
    type_into (dialog, "Username:", "again");
    assert_cmpstr (text_of (dialog, "Username:", 1), CompareOperator.EQ, "other");
    none.active = true;
    assert_false (revealer.reveal_child);
    assert_false (same.sensitive);
    none.active = false;
    assert_true (revealer.reveal_child);
    assert_true (same.sensitive);

    // Too short to be a server
    type_into (dialog, "Server URL:", "a");
    assert_false (save.sensitive);
}

void test_finalize_page () {
    var dialog = new OnlineAccounts.PagedDialog ();
    dialog.present ();
    var cancellable = new Cancellable ();
    var page = new OnlineAccounts.FinalizePage (new ThemedIcon ("x-office-calendar"), cancellable);
    dialog.push_page (page);

    page.show_error ("The server said no");
    assert_nonnull (find_label (dialog, "Could not save the account"));
    assert_nonnull (find_label (dialog, "The server said no"));
    assert_true (button (dialog, "Back").visible);

    page.show_success ();
    assert_nonnull (find_label (dialog, "Ready to go"));
    assert_false (button (dialog, "Back").visible);
    assert_true (dialog.default_widget == button (dialog, "Close"));

    var closed = false;
    dialog.close_request.connect (() => {
        closed = true;
        return false;
    });
    button (dialog, "Close").clicked ();
    assert_true (closed);
    assert_true (cancellable.is_cancelled ());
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
            assert_true ("CalDAV" in e.message);
            refused++;
        }
    });
    var imap = new OnlineAccounts.ImapDialog ();
    imap.load_configuration.begin (source, null, (obj, res) => {
        try {
            imap.load_configuration.end (res);
        } catch (Error e) {
            assert_true ("mail account" in e.message);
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
    assert_false (OnlineAccounts.GoaAccounts.is_goa_source (source));
    source.get_extension (E.SOURCE_EXTENSION_GOA);
    assert_true (OnlineAccounts.GoaAccounts.is_goa_source (source));

    var refused = false;
    var parent = new Gtk.Window ();
    OnlineAccounts.GoaAccounts.get_default ().add_account.begin ("no-such-provider", parent, (obj, res) => {
        try {
            OnlineAccounts.GoaAccounts.get_default ().add_account.end (res);
        } catch (Error e) {
            assert_true (e is IOError.NOT_SUPPORTED);
            refused = true;
        }
    });
    wait_for (() => refused);
    parent.destroy ();
}

/* A session bus of the test's own and no system bus: the real ones are never used.
 * Kept until the process ends, when its daemon is stopped with it */
TestDBus private_bus;

void start_bus () {
    var x11 = Environment.get_variable ("DISPLAY");
    var wayland = Environment.get_variable ("WAYLAND_DISPLAY");
    private_bus = new TestDBus (TestDBusFlags.NONE);
    private_bus.add_service_dir ("/usr/share/dbus-1/services"); // as any session bus has
    private_bus.up (); // which forgets the display
    if (x11 != null) {
        Environment.set_variable ("DISPLAY", x11, true);
    }
    if (wayland != null) {
        Environment.set_variable ("WAYLAND_DISPLAY", wayland, true);
    }
    Environment.set_variable ("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=/nonexistent/system-bus", true);
}

public int main (string[] args) {
    // The person's own accounts and keyring are not looked at
    Environment.set_variable ("GSETTINGS_BACKEND", "memory", true);
    Environment.set_variable ("GDK_DEBUG", "no-portals", true);
    Environment.set_variable ("ADW_DISABLE_PORTAL", "1", true);
    Test.init (ref args);
    start_bus ();
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);
    if (!Gtk.init_check ()) {
        return 77;
    }
    Adw.init ();
    Granite.init ();
    var caldav = new TestSuite ("caldav");
    caldav.add (new TestCase ("form", set_up_caldav, (fixture) => test_caldav_form (), tear_down));
    caldav.add (new TestCase ("unreachable", set_up_caldav, (fixture) => test_caldav_unreachable (), tear_down));
    TestSuite.get_root ().add_suite ((owned) caldav);
    var imap = new TestSuite ("imap");
    imap.add (new TestCase ("login-page", set_up_imap, (fixture) => test_imap_login_page (), tear_down));
    imap.add (new TestCase ("server-page", set_up_imap, (fixture) => test_imap_server_page (), tear_down));
    TestSuite.get_root ().add_suite ((owned) imap);
    Test.add_func ("/finalize/page", test_finalize_page);
    Test.add_func ("/sources/wrong-kind", test_wrong_source);
    Test.add_func ("/goa/sources", test_goa);
    return Test.run ();
}
