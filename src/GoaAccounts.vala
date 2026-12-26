/*
 * Oculus Desktop: Google, Microsoft and other OAuth accounts through GNOME Online Accounts (GOA).
 * GOA owns the credentials and the sign-in dialog (parented on the Switchboard window); the accounts
 * show up here as evolution-data-server sources through EDS' GOA module, like CalDAV and IMAP ones.
 */
public class OnlineAccounts.GoaAccounts : Object {
    public const string GOOGLE = "google";
    public const string MICROSOFT = "ms_graph";
    public const string OCULUS = "oculus";

    private static GoaAccounts? instance;
    private Goa.Client? client;

    public static unowned GoaAccounts get_default () {
        if (instance == null) {
            instance = new GoaAccounts ();
        }
        return instance;
    }

    public async Goa.Client get_client () throws Error {
        if (client == null) {
            client = yield new Goa.Client (null);
        }
        return client;
    }

    public static bool is_goa_source (E.Source e_source) {
        return e_source.has_extension (E.SOURCE_EXTENSION_GOA);
    }

    public async void add_account (string provider_type, Gtk.Widget parent) throws Error {
        var provider = Goa.Provider.get_for_provider_type (provider_type);
        if (provider == null) {
            throw new IOError.NOT_SUPPORTED ("GNOME Online Accounts has no “%s” provider", provider_type);
        }

        var goa_client = yield get_client ();
        try {
            yield provider.add_account (goa_client, parent, null);
        } catch (Error e) {
            // The user closing the sign-in dialog is not an error
            if (!(e is Goa.Error.DIALOG_DISMISSED)) {
                throw e;
            }
        }
    }

    private async Goa.Object? lookup (E.Source e_source) throws Error {
        var goa_client = yield get_client ();
        unowned var goa_extension = (E.SourceGoa) e_source.get_extension (E.SOURCE_EXTENSION_GOA);
        return goa_client.lookup_by_id (goa_extension.account_id);
    }

    /* Provider type ("google", "ms_graph", …) of a GOA-backed source, or null */
    public async string? get_provider_type (E.Source e_source) {
        try {
            var object = yield lookup (e_source);
            if (object != null && object.account != null) {
                return object.account.provider_type;
            }
        } catch (Error e) {
            warning ("Could not look up GOA account: %s", e.message);
        }
        return null;
    }

    public async void show_account (E.Source e_source, Gtk.Widget parent) throws Error {
        var object = yield lookup (e_source);
        if (object == null) {
            throw new IOError.NOT_FOUND ("No GNOME Online Accounts account for “%s”", e_source.display_name);
        }

        yield show_object (object, parent);
    }

    /* The account's own dialog, for an account however it was listed */
    public async void show_object (Goa.Object object, Gtk.Widget parent) throws Error {
        var provider = Goa.Provider.get_for_provider_type (object.account.provider_type);
        if (provider == null) {
            throw new IOError.NOT_SUPPORTED (
                "GNOME Online Accounts has no “%s” provider",
                object.account.provider_type
            );
        }

        var goa_client = yield get_client ();
        try {
            yield provider.show_account (goa_client, object, parent, null);
        } catch (Error e) {
            // The user closing the account dialog is not an error
            if (!(e is Goa.Error.DIALOG_DISMISSED)) {
                throw e;
            }
        }
    }

    public async void remove_account (E.Source e_source) throws Error {
        var object = yield lookup (e_source);
        if (object == null) {
            throw new IOError.NOT_FOUND ("No GNOME Online Accounts account for “%s”", e_source.display_name);
        }

        yield object.account.call_remove (null);
    }
}
