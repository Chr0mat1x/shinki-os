package os.shinki;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.os.Environment;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;

public class MainActivity extends Activity implements View.OnClickListener {

    private static final int REQ_STORAGE = 1001;
    private Button termuxBtn;
    private Button fdroidBtn;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        if (checkSelfPermission(android.Manifest.permission.WRITE_EXTERNAL_STORAGE)
                != PackageManager.PERMISSION_GRANTED) {
            // targetSdk 28: WRITE_EXTERNAL_STORAGE — runtime-разрешение
            requestPermissions(
                    new String[]{android.Manifest.permission.WRITE_EXTERNAL_STORAGE},
                    REQ_STORAGE);
        } else {
            buildUi(exportScripts());
        }
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] perms, int[] results) {
        super.onRequestPermissionsResult(code, perms, results);
        if (code == REQ_STORAGE) {
            boolean ok = results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED;
            buildUi(ok && exportScripts());
        }
    }

    private void buildUi(boolean scriptsOk) {
        boolean termux = isPackageInstalled("com.termux");
        String msg;
        if (termux && scriptsOk) {
            msg = "SHINKI OS готова к запуску!\n\n"
                    + "1) Открой Termux\n"
                    + "2) Выполни по одной строке:\n"
                    + "   termux-setup-storage\n"
                    + "   bash /sdcard/SHINKI/termux.sh\n\n"
                    + "3) Запуск одной командой:\n   shinki\n\n"
                    + "Пиши SHINKI команды словами:\n"
                    + "   «расшифровать хеш <хеш>»\n"
                    + "   «просканировать сайт <url>»";
        } else if (scriptsOk) {
            msg = "Termux не найден.\n\n"
                    + "Установи Termux из F-Droid (кнопка ниже), потом "
                    + "открой это приложение ещё раз.\n\n"
                    + "После установки Termux файлы уже лежат в "
                    + "/sdcard/SHINKI/.";
        } else {
            msg = "Не удалось получить доступ к хранилищу.\n"
                    + "Нажми «Открыть Termux», в нём выполни "
                    + "termux-setup-storage и разреши доступ к файлам.";
        }

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(40, 60, 40, 40);

        TextView title = new TextView(this);
        title.setText("SHINKI OS");
        title.setTextSize(26);
        root.addView(title);

        TextView sub = new TextView(this);
        sub.setText("terminal arsenal для Android");
        sub.setTextSize(15);
        root.addView(sub);

        TextView info = new TextView(this);
        info.setTextSize(15);
        info.setPadding(0, 24, 0, 24);
        info.setText(msg);
        root.addView(info);

        if (termux) {
            termuxBtn = new Button(this);
            termuxBtn.setText("Открыть Termux");
            termuxBtn.setOnClickListener(this);
            root.addView(termuxBtn);
        } else {
            fdroidBtn = new Button(this);
            fdroidBtn.setText("Скачать Termux (F-Droid)");
            fdroidBtn.setOnClickListener(this);
            root.addView(fdroidBtn);
        }

        ScrollView sv = new ScrollView(this);
        sv.addView(root);
        setContentView(sv);
    }

    @Override
    public void onClick(View v) {
        if (v == termuxBtn) {
            try {
                Intent i = getPackageManager().getLaunchIntentForPackage("com.termux");
                if (i != null) startActivity(i);
            } catch (Exception ignored) {}
        } else if (v == fdroidBtn) {
            startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(
                    "https://f-droid.org/packages/com.termux/")));
        }
    }

    private boolean isPackageInstalled(String pkg) {
        try {
            getPackageManager().getPackageInfo(pkg, 0);
            return true;
        } catch (PackageManager.NameNotFoundException e) {
            return false;
        }
    }

    /** Копирует termux.sh из assets в /sdcard/SHINKI/ */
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