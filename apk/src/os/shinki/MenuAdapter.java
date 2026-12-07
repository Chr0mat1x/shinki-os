package os.shinki;

import android.content.Context;
import android.graphics.Color;
import android.graphics.Typeface;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.TextView;

import java.util.List;

/** Адаптер меню SHINKI: зелёный терминальный стиль. */
class MenuAdapter extends ArrayAdapter<String> {

    MenuAdapter(Context c, List<String> items) {
        super(c, android.R.layout.simple_list_item_1, android.R.id.text1, items);
    }

    @Override
    public View getView(int pos, View v, ViewGroup parent) {
        View view = super.getView(pos, v, parent);
        TextView tv = view.findViewById(android.R.id.text1);
        tv.setTextColor(pos == 0
                ? Color.parseColor("#ffee77")
                : Color.parseColor("#33ff66"));
        tv.setTypeface(Typeface.MONOSPACE);
        tv.setTextSize(14);
        view.setBackgroundColor(Color.BLACK);
        return view;
    }
}