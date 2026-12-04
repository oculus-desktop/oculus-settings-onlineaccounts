/* Oculus Desktop: minimal binding for the part of libgoa-backend-1.0 used by the plug. The library ships no GIR. */
[CCode (cheader_filename = "goabackend/goabackend.h")]
namespace Goa {
    [CCode (type_id = "goa_provider_get_type ()")]
    public abstract class Provider : GLib.Object {
        [CCode (returns_floating_reference = false)]
        public static Goa.Provider? get_for_provider_type (string provider_type);
        public unowned string get_provider_type ();
        public string get_provider_name (Goa.Object? object);
        public GLib.Icon get_provider_icon (Goa.Object? object);
        [CCode (finish_name = "goa_provider_add_account_finish")]
        public async Goa.Object add_account (Goa.Client client, Gtk.Widget parent, GLib.Cancellable? cancellable = null) throws GLib.Error;
        [CCode (finish_name = "goa_provider_refresh_account_finish")]
        public async bool refresh_account (Goa.Client client, Goa.Object object, Gtk.Widget parent, GLib.Cancellable? cancellable = null) throws GLib.Error;
        [CCode (finish_name = "goa_provider_show_account_finish")]
        public async bool show_account (Goa.Client client, Goa.Object object, Gtk.Widget parent, GLib.Cancellable? cancellable = null) throws GLib.Error;
    }
}
