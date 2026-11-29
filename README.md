# Minhas Aulas

Player das videoaulas guardadas no **pCloud**, feito em Flutter para Android.

- Entra na conta do pCloud (pelo site — funciona com verificação em duas etapas — ou com e-mail e senha). Descobre sozinho se a conta é dos EUA ou da Europa.
- Mostra as pastas como cursos e módulos, com progresso.
- **Toca em segundo plano** (tela apagada / outro app), com controles na notificação, na tela de bloqueio e no fone.
- **Troca a qualidade no meio da aula** (Automática, Original, 720p, 480p, 360p, 240p) sem perder o ponto.
- Velocidade de 0,5x a 3x, segurar para 2x, toque duplo para pular, arrastar para avançar, brilho e volume deslizando.
- Lembra onde parou em cada aula, marca as assistidas, toca a próxima sozinho, timer para parar, janela flutuante, tela cheia, materiais (PDF) da pasta.

## Compilação

O GitHub Actions compila a cada envio para `main` e publica o APK em **Releases → ultima**:
https://github.com/Julio1021/player-pcloud/releases/download/ultima/minhas-aulas.apk

Para as atualizações instalarem por cima da versão anterior, o APK é assinado sempre com a mesma chave
(`android_chave/aulas.jks.enc`, criptografada). A senha fica no segredo **`CHAVE_SENHA`** do repositório
(Settings → Secrets and variables → Actions).

O relatório de cada compilação (análise, testes, build) e os prints das telas ficam na branch `saida`.
