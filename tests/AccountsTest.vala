/* The list of accounts and what its buttons do. The accounts are source files in a temporary home, read by a
 * real evolution-data-server registry on a private bus; GNOME Online Accounts is a fake on that bus. */

private HashTable<string, HashTable<string, Variant>> goa_account (string id, string type, string identity) {
    var properties = new HashTable<string, Variant> (str_hash, str_equal);
    properties.insert ("Id", new Variant.string (id));
    properties.insert ("ProviderType", new Variant.string (type));
    properties.insert ("ProviderName", new Variant.string (type == "google" ? "Google" : "Oculus Desktop"));
    properties.insert ("Identity", new Variant.string (identity));
    properties.insert ("PresentationIdentity", new Variant.string (identity));

    var interfaces = new HashTable<string, HashTable<string, Variant>> (str_hash, str_equal);
    interfaces.insert ("org.gnome.OnlineAccounts.Account", properties);
    return interfaces;
}

[DBus (name = "org.freedesktop.DBus.ObjectManager")]
public class FakeObjectManager : Object {
    public signal void interfaces_removed (ObjectPath path, string[] interfaces);

    public HashTable<ObjectPath, HashTable<string, HashTable<string, Variant>>> get_managed_objects () throws Error {
        var objects = new HashTable<ObjectPath, HashTable<string, HashTable<string, Variant>>> (str_hash, str_equal);
        objects.insert (
            new ObjectPath ("/org/gnome/OnlineAccounts/Accounts/account_1"),
            goa_account ("account_1", "google", "kim@example.test")
        );
        objects.insert (
            new ObjectPath ("/org/gnome/OnlineAccounts/Accounts/account_2"),
            goa_account ("account_2", "oculus", "kim@oculus.test")
        );
        return objects;
    }
}

[DBus (name = "org.gnome.OnlineAccounts.Account")]
public class FakeAccount : Object {
    [DBus (visible = false)]
    public int removed = 0;
    [DBus (visible = false)]
    public bool refuse = true;

    public void remove () throws Error {
        if (refuse) {
            throw new IOError.FAILED ("Not today");
        }
        removed++;
    }
}

/* A keyring with nothing in it */
[DBus (name = "org.freedesktop.Secret.Service")]
public class FakeSecrets : Object {
    public ObjectPath[] collections { owned get { return {}; } }

    public void open_session (
        string algorithm, Variant input, out Variant output, out ObjectPath result
    ) throws Error {
        // Asked for encryption first, the caller falls back to none
        if (algorithm != "plain") {
            throw new DBusError.NOT_SUPPORTED ("Only plain sessions");
        }
        output = new Variant.string ("");
        result = new ObjectPath ("/org/freedesktop/secrets/session/1");
    }

    public void search_items (
        HashTable<string, string> attributes, out ObjectPath[] unlocked, out ObjectPath[] locked
    ) throws Error {
        unlocked = {};
        locked = {};
    }
}

/* Passwords of sources that are new are stored here, and forgotten */
[DBus (name = "org.freedesktop.Secret.Collection")]
public class FakeCollection : Object {
    public void create_item (
        HashTable<string, Variant> properties,
        [DBus (signature = "(oayays)")] Variant secret,
        bool replace,
        out ObjectPath item,
        out ObjectPath prompt
    ) throws Error {
        item = new ObjectPath ("/org/freedesktop/secrets/collection/test/1");
        prompt = new ObjectPath ("/");
    }
}

private FakeAccount account;
private FakeAccount oculus_account;
private FakeObjectManager object_manager;
private Gtk.Window window;
private MainContext server_context;
private GenericArray<SocketService> mail_servers;
private OnlineAccounts.Plug plug;

private void write_source (string uid, string name, string rest) {
    var dir = Path.build_filename (Environment.get_variable ("XDG_CONFIG_HOME"), "evolution", "sources");
    DirUtils.create_with_parents (dir, 0700);
    try {
        FileUtils.set_contents (
            Path.build_filename (dir, uid + ".source"),
            "[Data Source]\nDisplayName=%s\nEnabled=true\nParent=\n\n%s".printf (name, rest)
        );
    } catch (Error e) {
        error (e.message);
    }
}

/* The row of the account with this name */
private Gtk.ListBoxRow? row (string name) {
    var rows = find_all (window, typeof (Gtk.ListBoxRow));
    for (var i = 0; i < rows.length; i++) {
        if (find_label (rows[i], name) != null) {
            return (Gtk.ListBoxRow) rows[i];
        }
    }
    return null;
}

private Gtk.Button? row_button (string name, string tooltip) {
    var buttons = find_all (row (name), typeof (Gtk.Button));
    for (var i = 0; i < buttons.length; i++) {
        if (((Gtk.Button) buttons[i]).tooltip_text == tooltip) {
            return (Gtk.Button) buttons[i];
        }
    }
    return null;
}

private string row_icon (string name) {
    return ((Gtk.Image) find_all (row (name), typeof (Gtk.Image))[0]).icon_name;
}

/* The visible window of this type, once it is there */
private Gtk.Window wait_for_window (Type type) {
    Gtk.Window? found = null;
    wait_for (() => {
        foreach (unowned var toplevel in Gtk.Window.list_toplevels ()) {
            if (toplevel.get_type ().is_a (type) && toplevel.visible) {
                found = (Gtk.Window) toplevel;
                return true;
            }
        }
        return false;
    });
    return found;
}

private void test_plug () {
    assert_cmpstr (plug.code_name, CompareOperator.EQ, "com.oculusdesktop.settings.onlineaccounts");
    assert_true (plug.supported_settings.has_key ("accounts/online"));
    assert_true (plug.get_widget () == plug.get_widget ());

    Gee.TreeMap<string, string>? results = null;
    plug.search.begin ("", (obj, res) => results = plug.search.end (res));
    wait_for (() => results != null);
    assert_cmpint (results.size, CompareOperator.EQ, 4);
    assert_true (results.has_key ("Online Accounts → IMAP"));
}

private void test_rows () {
    wait_for (() => row ("Work calendar") != null && row ("Kim's mail") != null && row ("kim@example.test") != null);
    // Local folders are not accounts
    assert_null (row ("On This Computer"));
    // Neither are the parts of a mail account
    assert_null (row ("Kim identity"));
    assert_null (row ("Kim transport"));

    assert_cmpstr (row_icon ("Work calendar"), CompareOperator.EQ, "onlineaccounts-webdav");
    assert_cmpstr (row_icon ("Kim's mail"), CompareOperator.EQ, "onlineaccounts-mail");
    wait_for (() => row_icon ("kim@example.test") == "onlineaccounts-google");
    assert_nonnull (row_button ("Work calendar", "Edit this account"));
    // Other kinds of collection can only be removed
    assert_null (row_button ("Other service", "Edit this account"));
    assert_nonnull (row_button ("Other service", "Remove this account"));
}

private void test_add_menu () {
    var items = find_all (window, typeof (OnlineAccounts.AccountMenuItem));
    assert_cmpint (items.length, CompareOperator.EQ, 5);
    var names = "";
    for (var i = 0; i < items.length; i++) {
        names += ((OnlineAccounts.AccountMenuItem) items[i]).primary_label + " ";
    }
    assert_cmpstr (names, CompareOperator.EQ, "Oculus Desktop Google Microsoft CalDAV IMAP ");

    ((Gtk.Button) items[3]).clicked ();
    var caldav = wait_for_window (typeof (OnlineAccounts.CaldavDialog));
    assert_true (caldav.transient_for == window);
    caldav.destroy ();

    ((Gtk.Button) items[4]).clicked ();
    var imap = wait_for_window (typeof (OnlineAccounts.ImapDialog));
    assert_true (imap.transient_for == window);
    imap.destroy ();
}

private void test_edit_mail () {
    row_button ("Kim's mail", "Edit this account").clicked ();
    var dialog = wait_for_window (typeof (OnlineAccounts.ImapDialog));
    assert_cmpstr (text_of (dialog, "Real Name"), CompareOperator.EQ, "Kim Example");
    assert_cmpstr (text_of (dialog, "Email"), CompareOperator.EQ, "kim@example.test");
    assert_cmpstr (text_of (dialog, "Account Display Name"), CompareOperator.EQ, "Kim's mail");
    // No password is stored, so it is asked for before going on
    assert_cmpstr (text_of (dialog, "Password"), CompareOperator.EQ, "");
    assert_false (button (dialog, "Next").sensitive);
    type_into (dialog, "Password", "test-only");
    button (dialog, "Next").clicked ();
    wait_for (() => find_label (dialog, "Server URL:") != null);

    assert_cmpstr (text_of (dialog, "Server URL:"), CompareOperator.EQ, "imap.invalid");
    assert_cmpstr (text_of (dialog, "Server URL:", 1), CompareOperator.EQ, "smtp.invalid");
    assert_cmpstr (text_of (dialog, "Username:"), CompareOperator.EQ, "kim-in");
    assert_cmpfloat (((Gtk.SpinButton) field (dialog, "Port:")).value, CompareOperator.EQ, 1993);
    assert_cmpfloat (((Gtk.SpinButton) field (dialog, "Port:", 1)).value, CompareOperator.EQ, 1587);
    // Nor for sending, which is what "no authentication required" leaves behind
    var checks = find_all (dialog, typeof (Gtk.CheckButton));
    assert_true (((Gtk.CheckButton) checks[0]).active);
    // Its own user name is kept, not replaced by the IMAP one
    assert_cmpstr (text_of (dialog, "Username:", 1), CompareOperator.EQ, "kim-out");
    assert_false (((Gtk.CheckButton) checks[1]).active);
    dialog.destroy ();
}

/* Just enough of a mail server to accept whatever is saved: IMAP or SMTP, on this computer only */
private bool serve_mail (SocketConnection connection, bool smtp) {
    try {
        var input = new DataInputStream (connection.input_stream);
        input.newline_type = DataStreamNewlineType.CR_LF;
        var output = connection.output_stream;
        size_t written;
        output.write_all ((smtp ? "220 test\r\n" : "* OK [CAPABILITY IMAP4rev1] test\r\n").data, out written);
        string? line;
        while ((line = input.read_line ()) != null) {
            string reply;
            if (smtp) {
                reply = line.has_prefix ("QUIT") ? "221 bye\r\n" : "250 OK\r\n";
            } else {
                var words = line.split (" ");
                reply = "%s OK done\r\n".printf (words[0]);
                if (words.length > 1 && words[1] == "CAPABILITY") {
                    reply = "* CAPABILITY IMAP4rev1\r\n" + reply;
                } else if (words.length > 1 && (words[1] == "LIST" || words[1] == "LSUB")) {
                    // Camel insists on an inbox
                    reply = "* %s () \"/\" INBOX\r\n".printf (words[1]) + reply;
                }
            }
            output.write_all (reply.data, out written);
        }
    } catch (Error e) {
        debug (e.message);
    }
    return true;
}

private uint16 start_mail_server (bool smtp) {
    var service = new ThreadedSocketService (8);
    uint16 port = 0;
    try {
        port = service.add_any_inet_port (null);
    } catch (Error e) {
        error (e.message);
    }
    service.run.connect ((connection) => serve_mail (connection, smtp));
    service.start ();
    mail_servers.add (service);
    return port;
}

/* The mail sources of this kind that the registry holds */
private uint sources_with (E.SourceRegistry registry, string extension) {
    return registry.list_sources (extension).length ();
}

private void test_save_mail () {
    // The servers accept from a thread of their own: saving talks to them with some blocking calls
    uint16 imap_port = 0;
    uint16 smtp_port = 0;
    var started = 0;
    server_context.invoke (() => {
        imap_port = start_mail_server (false);
        smtp_port = start_mail_server (true);
        AtomicInt.set (ref started, 1);
        return Source.REMOVE;
    });
    wait_for (() => AtomicInt.get (ref started) == 1);

    E.SourceRegistry registry;
    try {
        registry = new E.SourceRegistry.sync (null);
    } catch (Error e) {
        error (e.message);
    }
    // evolution-data-server has sources of its own, so only new ones matter
    var identities = sources_with (registry, E.SOURCE_EXTENSION_MAIL_IDENTITY);
    var transports = sources_with (registry, E.SOURCE_EXTENSION_MAIL_TRANSPORT);

    row_button ("Kim's mail", "Edit this account").clicked ();
    var dialog = wait_for_window (typeof (OnlineAccounts.ImapDialog));
    type_into (dialog, "Password", "test-only");
    button (dialog, "Next").clicked ();
    wait_for (() => find_label (dialog, "Server URL:") != null);

    type_into (dialog, "Server URL:", "127.0.0.1");
    type_into (dialog, "Server URL:", "127.0.0.1", 1);
    ((Gtk.ComboBox) field (dialog, "Encryption:")).active = 0;
    ((Gtk.ComboBox) field (dialog, "Encryption:", 1)).active = 0;
    ((Gtk.SpinButton) field (dialog, "Port:")).value = imap_port;
    ((Gtk.SpinButton) field (dialog, "Port:", 1)).value = smtp_port;
    button (dialog, "Log In").clicked ();

    // The account's own parts are written to, and no others appear
    var account = registry.ref_source ("mail-account");
    wait_for (() => {
        account = registry.ref_source ("mail-account");
        var transport = registry.ref_source ("mail-transport");
        var mail = (E.SourceMailAccount) account.get_extension (E.SOURCE_EXTENSION_MAIL_ACCOUNT);
        var sending = (E.SourceAuthentication) transport.get_extension (E.SOURCE_EXTENSION_AUTHENTICATION);
        return sources_with (registry, E.SOURCE_EXTENSION_MAIL_TRANSPORT) > transports || sending.port == smtp_port
            && mail.identity_uid != "";
    });
    assert_cmpuint (sources_with (registry, E.SOURCE_EXTENSION_MAIL_IDENTITY), CompareOperator.EQ, identities);
    assert_cmpuint (sources_with (registry, E.SOURCE_EXTENSION_MAIL_TRANSPORT), CompareOperator.EQ, transports);
    assert_cmpstr (((E.SourceMailAccount) account.get_extension (E.SOURCE_EXTENSION_MAIL_ACCOUNT)).identity_uid,
        CompareOperator.EQ, "mail-identity");
    dialog.destroy ();
}

private void test_edit_caldav () {
    row_button ("Work calendar", "Edit this account").clicked ();
    var dialog = wait_for_window (typeof (OnlineAccounts.CaldavDialog));
    assert_cmpstr (text_of (dialog, "Server URL"), CompareOperator.EQ, "https://127.0.0.1:1/calendars/");
    assert_cmpstr (text_of (dialog, "User Name"), CompareOperator.EQ, "kim");
    dialog.destroy ();
}

/* An Oculus Desktop account has no source, so it is listed from Online Accounts itself */
private void test_oculus () {
    wait_for (() => row ("kim@oculus.test") != null);
    assert_cmpstr (row_icon ("kim@oculus.test"), CompareOperator.EQ, "onlineaccounts-oculus");

    // Without our Online Accounts there is no such provider, and editing says so
    row_button ("kim@oculus.test", "Edit this account").clicked ();
    var shown = false;
    var until = get_monotonic_time () + 3 * TimeSpan.SECOND;
    wait_for (() => {
        foreach (unowned var toplevel in Gtk.Window.list_toplevels ()) {
            var message = toplevel as Granite.MessageDialog;
            if (message != null && message.visible && message.primary_text == "Edit account failed") {
                message.response (Gtk.ResponseType.CLOSE);
                shown = true;
            }
        }
        return shown || get_monotonic_time () > until;
    });

    row_button ("kim@oculus.test", "Remove this account").clicked ();
    var dialog = (Granite.MessageDialog) wait_for_window (typeof (Granite.MessageDialog));
    assert_cmpstr (dialog.primary_text, CompareOperator.EQ, "Remove “kim@oculus.test” from this device");
    dialog.response (Gtk.ResponseType.ACCEPT);
    wait_for (() => oculus_account.removed == 1);

    object_manager.interfaces_removed (
        new ObjectPath ("/org/gnome/OnlineAccounts/Accounts/account_2"),
        { "org.gnome.OnlineAccounts.Account" }
    );
    wait_for (() => row ("kim@oculus.test") == null);
}

private void test_remove () {
    row_button ("Work calendar", "Remove this account").clicked ();
    var dialog = (Granite.MessageDialog) wait_for_window (typeof (Granite.MessageDialog));
    assert_cmpstr (dialog.primary_text, CompareOperator.EQ, "Remove “Work calendar” from this device");
    dialog.response (Gtk.ResponseType.CANCEL);
    wait_for (() => !dialog.visible);
    assert_nonnull (row ("Work calendar"));

    row_button ("Work calendar", "Remove this account").clicked ();
    dialog = (Granite.MessageDialog) wait_for_window (typeof (Granite.MessageDialog));
    dialog.response (Gtk.ResponseType.ACCEPT);
    wait_for (() => row ("Work calendar") == null);
    var file = Path.build_filename (Environment.get_variable ("XDG_CONFIG_HOME"), "evolution", "sources", "caldav.source");
    wait_for (() => !FileUtils.test (file, EXISTS));
    assert_nonnull (row ("Kim's mail"));

    // Online Accounts owns its accounts, so it is the one asked to remove them; a refusal is shown
    row_button ("kim@example.test", "Remove this account").clicked ();
    dialog = (Granite.MessageDialog) wait_for_window (typeof (Granite.MessageDialog));
    dialog.response (Gtk.ResponseType.ACCEPT);
    Granite.MessageDialog? failed = null;
    wait_for (() => {
        foreach (unowned var toplevel in Gtk.Window.list_toplevels ()) {
            var message = toplevel as Granite.MessageDialog;
            if (message != null && message.visible && message.primary_text == "Remove account failed") {
                failed = message;
            }
        }
        return failed != null;
    });
    assert_true ("kim@example.test" in failed.secondary_text);
    failed.response (Gtk.ResponseType.CLOSE);
    wait_for (() => !failed.visible);
    assert_nonnull (row ("kim@example.test"));

    account.refuse = false;
    row_button ("kim@example.test", "Remove this account").clicked ();
    dialog = (Granite.MessageDialog) wait_for_window (typeof (Granite.MessageDialog));
    dialog.response (Gtk.ResponseType.ACCEPT);
    wait_for (() => account.removed == 1);
}

/* The accounts, written once before the registry starts: files put in place under a running registry are not read
 * the way it reads them at login (the Online Accounts source gets a second row, and the mail transport one of its
 * own), so the cases share them, and the one that removes accounts runs last */
private void write_sources () {
    write_source ("caldav", "Work calendar", """[Collection]
BackendName=webdav
Identity=kim

[WebDAV Backend]
ResourcePath=/calendars/

[Security]
Method=tls

[Authentication]
Host=127.0.0.1
Port=1
User=kim
""");
    write_source ("mail-account", "Kim's mail", """[Mail Account]
BackendName=imapx
IdentityUid=mail-identity

[Security]
Method=ssl-on-alternate-port

[Authentication]
Host=imap.invalid
Port=1993
User=kim-in
""");
    write_source ("mail-identity", "Kim identity", """[Mail Identity]
Address=kim@example.test
Name=Kim Example

[Mail Submission]
TransportUid=mail-transport
""");
    write_source ("mail-transport", "Kim transport", """[Mail Transport]
BackendName=smtp

[Security]
Method=starttls-on-standard-port

[Authentication]
Host=smtp.invalid
Port=1587
User=kim-out
""");
    write_source ("google", "Google account", "[GNOME Online Accounts]\nAccountId=account_1\n\n[Collection]\nBackendName=google\nCalendarEnabled=false\nContactsEnabled=false\nMailEnabled=false\n");
    write_source ("other", "Other service", "[Collection]\nBackendName=none\nCalendarEnabled=false\nContactsEnabled=false\nMailEnabled=false\n");
}

/* Each case gets the page anew, the stand-in account as at first and its own mail servers */
private void set_up (void* fixture) {
    account.refuse = true;
    account.removed = 0;
    oculus_account.removed = 0;

    plug = new OnlineAccounts.Plug ();
    window = new Gtk.Window () { child = plug.get_widget () };
    window.present ();
}

private void tear_down (void* fixture) {
    var toplevels = Gtk.Window.list_toplevels ();
    foreach (unowned var toplevel in toplevels) {
        ((Gtk.Window) toplevel).destroy ();
    }
    window = null;
    plug = null;

    // A save that was started goes on after its dialog is gone, talking to the servers: let it end before they do
    if (mail_servers.length > 0) {
        var until = get_monotonic_time () + 3 * TimeSpan.SECOND;
        wait_for (() => get_monotonic_time () > until);
    }

    foreach (unowned var service in mail_servers.data) {
        service.stop ();
        service.close ();
    }
    mail_servers.remove_range (0, mail_servers.length);
}

public int main (string[] args) {
    // A home, a runtime folder and a session bus of the test's own, so that the person's own accounts are never listed
    // or removed. The services the bus starts (evolution-data-server) inherit all of it.
    string home;
    try {
        home = DirUtils.make_tmp ("accounts-XXXXXX");
    } catch (FileError e) {
        error (e.message);
    }
    Environment.set_variable ("HOME", home, true);
    Environment.set_variable ("XDG_CONFIG_HOME", home + "/config", true);
    Environment.set_variable ("XDG_DATA_HOME", home + "/data", true);
    Environment.set_variable ("XDG_CACHE_HOME", home + "/cache", true);
    Environment.set_variable ("XDG_RUNTIME_DIR", home + "/run", true);
    DirUtils.create (home + "/run", 0700);
    Environment.set_variable ("GSETTINGS_BACKEND", "memory", true);
    Environment.set_variable ("GDK_DEBUG", "no-portals", true);
    Environment.set_variable ("ADW_DISABLE_PORTAL", "1", true);
    Environment.set_variable ("GIO_USE_VFS", "local", true);
    // No system services either
    Environment.set_variable ("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=" + home + "/no-system-bus", true);

    Test.init (ref args);
    var x11 = Environment.get_variable ("DISPLAY");
    var wayland = Environment.get_variable ("WAYLAND_DISPLAY");
    var test_bus = new TestDBus (TestDBusFlags.NONE);
    test_bus.add_service_dir ("/usr/share/dbus-1/services");
    test_bus.up (); // which forgets the display
    if (x11 != null) {
        Environment.set_variable ("DISPLAY", x11, true);
    }
    if (wayland != null) {
        Environment.set_variable ("WAYLAND_DISPLAY", wayland, true);
    }
    Log.set_always_fatal (LogLevelFlags.LEVEL_ERROR | LogLevelFlags.LEVEL_CRITICAL);
    if (!Gtk.init_check ()) {
        DirUtils.remove (home + "/run");
        DirUtils.remove (home);
        return 77;
    }
    Adw.init ();
    Granite.init ();

    account = new FakeAccount ();
    oculus_account = new FakeAccount () { refuse = false };
    object_manager = new FakeObjectManager ();
    try {
        var bus = Bus.get_sync (BusType.SESSION);
        bus.exit_on_close = false;
        bus.register_object ("/org/gnome/OnlineAccounts", object_manager);
        bus.register_object ("/org/gnome/OnlineAccounts/Accounts/account_2", oculus_account);
        bus.register_object ("/org/gnome/OnlineAccounts/Accounts/account_1", account);
        bus.call_sync ("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RequestName",
            new Variant ("(su)", "org.gnome.OnlineAccounts", 0), null, DBusCallFlags.NONE, -1);
    } catch (Error e) {
        error (e.message);
    }

    // The dialogs ask the keyring with blocking calls, so it answers from a thread of its own
    var context = new MainContext ();
    server_context = context;
    mail_servers = new GenericArray<SocketService> ();
    var loop = new MainLoop (context);
    var ready = 0;
    var keyring = new Thread<void> ("keyring", () => {
        context.push_thread_default ();
        try {
            var bus = Bus.get_sync (BusType.SESSION);
            bus.register_object ("/org/freedesktop/secrets", new FakeSecrets ());
            bus.register_object ("/org/freedesktop/secrets/aliases/default", new FakeCollection ());
            bus.call_sync ("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RequestName",
                new Variant ("(su)", "org.freedesktop.secrets", 0), null, DBusCallFlags.NONE, -1);
        } catch (Error e) {
            error (e.message);
        }
        AtomicInt.set (ref ready, 1);
        loop.run ();
    });
    while (AtomicInt.get (ref ready) == 0) {
        Thread.usleep (1000);
    }

    write_sources ();
    var plug_suite = new TestSuite ("plug");
    plug_suite.add (new TestCase ("properties", set_up, (fixture) => test_plug (), tear_down));
    TestSuite.get_root ().add_suite ((owned) plug_suite);
    var suite = new TestSuite ("accounts");
    suite.add (new TestCase ("rows", set_up, (fixture) => test_rows (), tear_down));
    suite.add (new TestCase ("add-menu", set_up, (fixture) => test_add_menu (), tear_down));
    suite.add (new TestCase ("edit-mail", set_up, (fixture) => test_edit_mail (), tear_down));
    suite.add (new TestCase ("save-mail", set_up, (fixture) => test_save_mail (), tear_down));
    suite.add (new TestCase ("edit-caldav", set_up, (fixture) => test_edit_caldav (), tear_down));
    suite.add (new TestCase ("oculus", set_up, (fixture) => test_oculus (), tear_down));
    suite.add (new TestCase ("remove", set_up, (fixture) => test_remove (), tear_down));
    TestSuite.get_root ().add_suite ((owned) suite);
    var result = Test.run ();

    loop.quit ();
    keyring.join ();
    test_bus.stop ();
    try {
        new Subprocess (SubprocessFlags.NONE, "rm", "-rf", home).wait ();
    } catch (Error e) {
        warning (e.message);
    }
    return result;
}
