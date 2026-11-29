#!/usr/bin/env python3
"""Aplica a configuração nativa do Android depois de `flutter create .`.

Uso (na raiz do projeto):
    flutter create --org br.com.julio --project-name aulas --platforms=android .
    python3 tool/configurar_android.py
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys

RAIZ = pathlib.Path(__file__).resolve().parent.parent
PLAT = RAIZ / "platform" / "android"
SENHA = os.environ.get("CHAVE_SENHA", "")
ALIAS = "aulas"


def ok(msg):
    print(f"  ✓ {msg}")


def chave():
    """Descriptografa a chave de assinatura fixa (a senha vem do segredo CHAVE_SENHA)."""
    enc = RAIZ / "android_chave" / "aulas.jks.enc"
    if not SENHA or not enc.exists():
        return None
    destino = RAIZ / "android" / "app" / "aulas.jks"
    r = subprocess.run(["openssl", "enc", "-d", "-aes-256-cbc", "-pbkdf2", "-iter", "200000",
                        "-in", str(enc), "-out", str(destino), "-pass", "env:CHAVE_SENHA"])
    if r.returncode != 0:
        print("  ! A senha do segredo CHAVE_SENHA não abre a chave.")
        return None
    return destino


def main():
    app = RAIZ / "android" / "app"
    if not app.exists():
        sys.exit("Pasta android/ não encontrada. Rode antes: flutter create --platforms=android .")
    principal = app / "src" / "main"
    shutil.copy(PLAT / "AndroidManifest.xml", principal / "AndroidManifest.xml")
    ok("AndroidManifest.xml (segundo plano, janela flutuante, login)")

    for f in (PLAT / "res").rglob("*"):
        if f.is_file():
            d = principal / "res" / f.relative_to(PLAT / "res")
            d.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(f, d)
    ok("recursos (tema escuro, ícone da notificação)")

    kt = principal / "kotlin" / "br" / "com" / "julio" / "aulas"
    kt.mkdir(parents=True, exist_ok=True)
    for velho in principal.rglob("MainActivity.*"):
        velho.unlink()
    for f in (PLAT / "kotlin").glob("*.kt"):
        shutil.copy(f, kt / f.name)
    ok("código nativo (MainActivity)")

    jks = chave()
    kts = app / "build.gradle.kts"
    if not kts.exists():
        sys.exit("build.gradle.kts não encontrado")
    s = kts.read_text()
    if jks and 'create("aulas")' not in s:
        bloco = (
            "    signingConfigs {\n"
            '        create("aulas") {\n'
            f'            storeFile = file("{jks}")\n'
            '            storePassword = System.getenv("CHAVE_SENHA")\n'
            f'            keyAlias = "{ALIAS}"\n'
            '            keyPassword = System.getenv("CHAVE_SENHA")\n'
            "        }\n"
            "    }\n\n"
            "    buildTypes {"
        )
        s = s.replace("    buildTypes {", bloco, 1)
        s = s.replace('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = signingConfigs.getByName("aulas")')
        if 'getByName("aulas")' not in s:
            sys.exit("Não consegui configurar a assinatura no build.gradle.kts")
    s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 26", s)
    kts.write_text(s)
    ok("build.gradle.kts (minSdk 26" + (", assinatura fixa)" if jks else ", SEM chave fixa)"))
    if not jks:
        print("  ! Sem o segredo CHAVE_SENHA o APK sai com assinatura temporária:")
        print("    as atualizações não vão instalar por cima da versão anterior.")

    # o "lint" do release às vezes quebra em plugins por bug do próprio lint: desliga
    raiz_kts = RAIZ / "android" / "build.gradle.kts"
    if raiz_kts.exists() and "lintVital" not in raiz_kts.read_text():
        with raiz_kts.open("a") as f:
            f.write('\nsubprojects {\n    tasks.configureEach {\n'
                    '        if (name.startsWith("lintVital") || name.contains("LintVital")) enabled = false\n'
                    '    }\n}\n')
        ok("lint do release desligado")

    wt = RAIZ / "test" / "widget_test.dart"
    if wt.exists() and "MyApp" in wt.read_text():
        wt.unlink()
        ok("removido test/widget_test.dart do modelo")


if __name__ == "__main__":
    print("Configurando o Android…")
    main()
    print("Pronto.")
