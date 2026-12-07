package os.shinki;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ActivityNotFoundException;
import android.content.DialogInterface;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.graphics.Typeface;
import android.net.Uri;
import android.os.Bundle;
import android.os.Environment;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.widget.AdapterView;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.TextView;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayList;

/**
 * SHINKI OS — оболочка (лаунчер) для Android.
 * Чёрный терминальный интерфейс, меню и строка ввода «команд словами».
 * Реальные тулы выполняются через Termux (запускается bash run.sh "<фраза>").
 */
public class LauncherActivity extends Activity
        implements AdapterView.OnItemClickListener,
                   TextView.OnEditorActionListener,
                   View.OnClickListener,
                   DialogInterface.OnClickListener {

    private static final int REQ_STORAGE = 7;
    private static final int DLG_INSTALL = 1;
    private static final int DLG_SETUP = 2;
    private int dlgAction = 0;
    private static final String TERMUX = "com.termux";
    private static final String RUN_CMD = "com.termux.RUN_COMMAND";
    private static final String RUN_ACTIVITY = "com.termux.app.RunCommandActivity";
    private static final String TERMUX_HOME = "/data/data/com.termux/files/home";
    private static final String RUN_SH = TERMUX_HOME + "/shinki-os/run.sh";

    private static final String GREEN = "#33ff66";

    private final ArrayList<String> items = new ArrayList<>();
    private final ArrayList<String> commands = new ArrayList<>();
    private ArrayAdapter<String> adapter;
    private TextView status;
    private EditText input;

    private static final String BANNER =
            "#### SHINKI OS v0.4 ####\n"
          + "  terminal arsenal — Android\n"
          + "  __x__  терминальная оболочка\n"
          + "===============================";

    // действия главного меню оболочки
    private void fillMenu() {
        items.clear();
        commands.clear();
        add(">  ОТКРЫТЬ ОБОЛОЧКУ SHINKI (терминал)", "");
        add("Просканировать сайт  (whatweb→sqlmap→nikto)", "просканировать сайт");
        add("Сканировать порты    (nmap)", "просканировать порты");
        add("Расшифровать хеш     (hashid + john)", "расшифровать хеш");
        add("Перебрать пароли     (hydra)", "перебрать пароли");
        add("Взломать Wi-Fi       (aircrack-ng)", "взломать wifi");
        add("Проверить инструменты", "?checks");
        add("Подготовить Termux   (установка)", "?setup");
        add("Помощь и примеры команд", "?help");
    }

    private void add(String label, String cmd) {
        items.add(label);
        commands.add(cmd);
    }

    @Override
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        buildUi();
        if (checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE)
                != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(
                    new String[]{android.Manifest.permission.WRITE_EXTERNAL_STORAGE},
                    REQ_STORAGE);
        } else {
            maybePrepare();
        }
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] perms, int[] results) {
        super.onRequestPermissionsResult(code, perms, results);
        if (code == REQ_STORAGE) {
            maybePrepare();
        }
    }

    private void maybePrepare() {
        if (exportScripts()) {
            maybeShowWelcome();
        }
    }

    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.BLACK);

        TextView title = new TextView(this);
        title.setTextColor(Color.parseColor(GREEN));
        title.setTextSize(13);
        title.setTypeface(Typeface.MONOSPACE);
        title.setText(BANNER);
        title.setGravity(Gravity.CENTER);
        root.addView(title);

        status = new TextView(this);
        status.setTextColor(Color.parseColor("#8aff8a"));
        status.setTextSize(12);
        status.setTypeface(Typeface.MONOSPACE);
        status.setPadding(20, 14, 20, 4);
        status.setText("Выбери действие или напиши команду словами ↓");
        root.addView(status);

        fillMenu();
        ListView list = new ListView(this);
        list.setBackgroundColor(Color.BLACK);
        list.setDivider(null);
        adapter = new MenuAdapter(this, items);
        list.setAdapter(adapter);
        list.setOnItemClickListener(this);
        root.addView(list, new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));

        // строка ввода «оболочки»
        LinearLayout row = new LinearLayout(this);
        row.setPadding(16, 8, 16, 8);
        TextView prompt = new TextView(this);
        prompt.setText("shinki:~$");
        prompt.setTextColor(Color.parseColor("#ffee77"));
        prompt.setTypeface(Typeface.MONOSPACE);
        row.addView(prompt);

        input = new EditText(this);
        input.setHint("расшифровать хеш 5f4dcc3b5aa765d61d8327deb882cf99");
        input.setHintTextColor(Color.parseColor("#4c4c4c"));
        input.setTextColor(Color.parseColor(GREEN));
        input.setTypeface(Typeface.MONOSPACE);
        input.setSingleLine(true);
        input.setImeOptions(android.view.inputmethod.EditorInfo.IME_ACTION_GO);
        input.setOnEditorActionListener(this);
        row.addView(input, new LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.WRAP_CONTENT, 1f));

        Button go = new Button(this);
        go.setText("▶");
        go.setOnClickListener(this);
        row.addView(go);
        root.addView(row);

        setContentView(root);
    }

    @Override
    public void onItemClick(AdapterView<?> parent, View view, int position, long id) {
        onCommand(commands.get(position));
    }

    @Override
    public boolean onEditorAction(TextView v, int actionId, KeyEvent event) {
        if (actionId == android.view.inputmethod.EditorInfo.IME_ACTION_GO
                || actionId == android.view.inputmethod.EditorInfo.IME_ACTION_DONE) {
            runInput();
            return true;
        }
        return false;
    }

    @Override
    public void onClick(View v) {
        runInput();
    }

    private void runInput() {
        String t = input.getText().toString().trim();
        if (t.isEmpty()) {
            onCommand("");
        } else {
            onCommand(t);
        }
        input.setText("");
    }

    private void onCommand(String cmd) {
        switch (cmd) {
            case "?help":
                showHelp();
                return;
            case "?setup":
                doSetup();
                return;
            case "?checks":
                runTermux("?checks");
                return;
            case "":
                runTermux("");
                return;
            default:
                runTermux(cmd);
        }
    }

    /** Запуск через Termux. phrase="" — полный интерактивный терминал SHINKI. */
    private void runTermux(String phrase) {
        if (!hasTermux()) {
            promptInstallTermux();
            return;
        }
        String[] args = {RUN_SH, phrase};
        Intent i = new Intent(RUN_CMD);
        i.setClassName(TERMUX, RUN_ACTIVITY);
        i.putExtra("com.termux.RUN_COMMAND_PATH", "bash");
        i.putExtra("com.termux.RUN_COMMAND_ARGUMENTS", args);
        i.putExtra("com.termux.RUN_COMMAND_WORKDIR", TERMUX_HOME);
        i.putExtra("com.termux.RUN_COMMAND_BACKGROUND", false);
        i.putExtra("com.termux.RUN_COMMAND_WAIT", false);
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try {
            startActivity(i);
        } catch (SecurityException e) {
            needAllowExternal();
        } catch (ActivityNotFoundException e) {
            openTermux();
        }
    }

    private boolean hasTermux() {
        try {
            getPackageManager().getPackageInfo(TERMUX, 0);
            return true;
        } catch (PackageManager.NameNotFoundException e) {
            return false;
        }
    }

    private void openTermux() {
        try {
            Intent launcher = getPackageManager().getLaunchIntentForPackage(TERMUX);
            if (launcher != null) startActivity(launcher);
        } catch (Exception ignored) {}
    }

    private void promptInstallTermux() {
        dlgAction = DLG_INSTALL;
        new AlertDialog.Builder(this)
                .setTitle("Нужен Termux")
                .setMessage("SHINKI выполняет команды через Termux.\n\n"
                        + "Установи Termux из F-Droid, потом вернись в приложение.")
                .setPositiveButton("Скачать Termux", this)
                .setNegativeButton("Назад", null)
                .show();
    }

    private void needAllowExternal() {
        new AlertDialog.Builder(this)
                .setTitle("Нужно разрешение Termux")
                .setMessage("В Termux открой: ... → Настройки (Settings)\n"
                        + "и включи «Разрешить внешние приложения»\n"
                        + "(Allow external apps), потом повтори запуск.")
                .setNegativeButton("ОК", null)
                .show();
    }

    private void showHelp() {
        new AlertDialog.Builder(this)
                .setTitle("Команды словами — примеры")
                .setMessage("расшифровать хеш 5f4dcc3b5aa765d61d8327deb882cf99\n"
                        + "просканировать сайт example.com\n"
                        + "проверить порты 10.0.0.5\n"
                        + "перебрать пароли по ssh на 10.0.0.5\n"
                        + "взломать wifi\n"
                        + "помощь\n\n"
                        + "Первый запуск: открой Termux и выполни\n"
                        + "  termux-setup-storage\n"
                        + "  bash /sdcard/SHINKI/termux.sh\n"
                        + "Это установит инструменты и SHINKI.")
                .setPositiveButton("Понятно", null)
                .show();
    }

    private void doSetup() {
        String ok = exportScripts() ? "Файлы подготовлены: /sdcard/SHINKI/termux.sh"
                : "Не удалось записать /sdcard/SHINKI/ (нет разрешения на хранилище).";
        dlgAction = DLG_SETUP;
        new AlertDialog.Builder(this)
                .setTitle("Подготовка Termux")
                .setMessage(ok + "\n\nЗатем в Termux:\n"
                        + "  termux-setup-storage\n"
                        + "  bash /sdcard/SHINKI/termux.sh")
                .setPositiveButton("Открыть Termux", this)
                .setNegativeButton("Назад", null)
                .show();
    }

    @Override
    public void onClick(DialogInterface dialog, int which) {
        if (which != DialogInterface.BUTTON_POSITIVE) {
            dialog.dismiss();
            return;
        }
        switch (dlgAction) {
            case DLG_INSTALL:
                startActivity(new Intent(Intent.ACTION_VIEW,
                        Uri.parse("https://f-droid.org/packages/com.termux/")));
                break;
            case DLG_SETUP:
                openTermux();
                break;
            default:
                break;
        }
        dialog.dismiss();
    }

    private void maybeShowWelcome() {
        if (prefs().getBoolean("welcomed", false)) {
            return;
        }
        prefs().edit().putBoolean("welcomed", true).apply();
        showHelp();
    }

    private android.content.SharedPreferences prefs() {
        return getSharedPreferences("shinki", MODE_PRIVATE);
    }

    private boolean exportScripts() {
        try {
            File dir = new File(Environment.getExternalStorageDirectory(), "SHINKI");
            if (!dir.exists() && !dir.mkdirs()) return false;
            File out = new File(dir, "termux.sh");
            InputStream in = getAssets().open("shinki/termux.sh");
            OutputStream os = new FileOutputStream(out);
            byte[] buf = new byte[16384];
            int n;
            while ((n = in.read(buf)) > 0) os.write(buf, 0, n);
            os.close();
            in.close();
            return out.exists();
        } catch (Exception e) {
            return false;
        }
    }
}