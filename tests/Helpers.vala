/* Finding and waiting for widgets, for both test programs */

[CCode (cname = "g_assert_cmpint", cheader_filename = "glib.h")]
extern void assert_cmpint64 (int64 n1, CompareOperator cmp, int64 n2);

delegate bool Condition ();

void wait_for (owned Condition done) {
    var until = get_monotonic_time () + 10 * TimeSpan.SECOND;
    while (!done ()) {
        assert_cmpint64 (get_monotonic_time (), CompareOperator.LT, until);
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
    assert_nonnull (found);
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
