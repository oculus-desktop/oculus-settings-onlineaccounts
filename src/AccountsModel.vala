/*
* Copyright 2021 elementary, Inc. (https://elementary.io)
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

public class OnlineAccounts.AccountsModel : Object {
    public ListStore accounts_liststore { get; private set; }

    private Goa.Client goa_client;
    private E.SourceRegistryWatcher collection_extension_watcher;
    private E.SourceRegistryWatcher mail_account_extension_watcher;

    construct {
        /* E.Source for what Evolution Data Server knows, Goa.Object for what it does not */
        accounts_liststore = new ListStore (typeof (Object));

        init_registry.begin ();
        init_goa.begin ();
    }

    /* An Oculus Desktop account has no mail or calendar, so there is no source for it: it comes straight from
     * GNOME Online Accounts */
    private async void init_goa () {
        try {
            goa_client = yield GoaAccounts.get_default ().get_client ();
        } catch (Error e) {
            critical (e.message);
            return;
        }

        goa_client.account_added.connect (add_goa_object);
        goa_client.account_removed.connect (remove_goa_object);
        goa_client.account_changed.connect (change_goa_object);
        foreach (var object in goa_client.get_accounts ()) {
            add_goa_object (object);
        }
    }

    private void add_goa_object (Goa.Object object) {
        uint position;
        if (object.account == null || object.account.provider_type != GoaAccounts.OCULUS
            || accounts_liststore.find (object, out position)) {
            return;
        }

        accounts_liststore.append (object);
    }

    private void remove_goa_object (Goa.Object object) {
        uint position;
        if (accounts_liststore.find (object, out position)) {
            accounts_liststore.remove (position);
        }
    }

    /* The row is made anew, with the account's new name */
    private void change_goa_object (Goa.Object object) {
        uint position;
        if (accounts_liststore.find (object, out position)) {
            accounts_liststore.items_changed (position, 1, 1);
        }
    }

    private async void init_registry () {
        try {
            var registry = yield new E.SourceRegistry (null);

            collection_extension_watcher = new E.SourceRegistryWatcher (registry, E.SOURCE_EXTENSION_COLLECTION);
            collection_extension_watcher.appeared.connect (add_esource);
            collection_extension_watcher.disappeared.connect (remove_esource);
            collection_extension_watcher.reclaim ();

            mail_account_extension_watcher = new E.SourceRegistryWatcher (registry, E.SOURCE_EXTENSION_MAIL_ACCOUNT);
            mail_account_extension_watcher.appeared.connect (add_esource);
            mail_account_extension_watcher.disappeared.connect (remove_esource);
            mail_account_extension_watcher.reclaim ();
        } catch (Error e) {
            critical (e.message);
        }
    }

    private void add_esource (E.Source e_source) {
        uint position;
        if (accounts_liststore.find (e_source, out position)) {
            return;
        }

        // Ignore children of collection accounts
        if (e_source.parent != null) {
            return;
        }

        // Ignore "Search", "On This Computer" and "local_mbox"
        if (e_source.has_extension (E.SOURCE_EXTENSION_MAIL_ACCOUNT)) {
            unowned var mail_source = (E.SourceMailAccount) e_source.get_extension (E.SOURCE_EXTENSION_MAIL_ACCOUNT);
            if (mail_source.backend_name == "vfolder" || mail_source.backend_name == "maildir" || mail_source.backend_name == "mbox" ) {
                return;
            }
        }

        accounts_liststore.append (e_source);
    }

    private void remove_esource (E.Source e_source) {
        uint position;
        if (accounts_liststore.find (e_source, out position)) {
            accounts_liststore.remove (position);
        }
    }
}
