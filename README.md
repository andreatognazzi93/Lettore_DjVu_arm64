# Lettore DjVu

**[Scarica l’app per Mac Apple Silicon](https://github.com/andreatognazzi93/Lettore_DjVu_arm64/releases/latest/download/Lettore_DjVu_arm64.zip)** · [Tutte le versioni](https://github.com/andreatognazzi93/Lettore_DjVu_arm64/releases)

Lettore per Mac con processore Apple Silicon e macOS 15 o successivo. Non richiede connessione a Internet né l'installazione di altri programmi.

Scarica ed estrai `Lettore DjVu.zip`, apri `Lettore DjVu.app`, poi scegli **Apri…** e seleziona un file `.djvu` o `.djv`. Scorri il documento con il mouse o il trackpad per passare da una pagina alla successiva. Nella barra laterale puoi scorrere le miniature e fare clic su una pagina per raggiungerla. Puoi anche usare le frecce o digitare il numero di pagina e premere Invio; i pulsanti −, + e Adatta regolano la dimensione. Il numero mostrato si riferisce alla posizione nel file, che può differire dalla numerazione stampata nel libro.

Per creare un PDF, apri il documento e scegli **File → Esporta in PDF…**, poi seleziona dove salvarlo. L'esportazione include tutte le pagine come immagini: il testo non è selezionabile nel PDF.

La barra di ricerca trova parole o frasi nel testo incorporato e permette di passare tra le pagine che contengono risultati. La ricerca non esegue il riconoscimento OCR e non evidenzia il testo sulla pagina; se il file contiene solo immagini, il testo non è ricercabile. Nel menu **Impostazioni → Lingua** puoi scegliere italiano, inglese, francese o spagnolo.

L'app è firmata localmente, ma non è distribuita con firma Apple Developer o notarizzazione. macOS può richiedere di autorizzarne l'apertura nelle impostazioni di Privacy e sicurezza.

## Sorgenti e ricompilazione

Il codice dell'interfaccia è in `Sources/main.swift`. Il motore è [DjVuLibre](https://djvu.sourceforge.net/), distribuito con la sua licenza GPL in `LICENSE-DjVuLibre.txt`. I sorgenti originali della versione utilizzata sono disponibili presso [SourceForge](https://downloads.sourceforge.net/project/djvu/DjVuLibre/3.5.30/djvulibre-3.5.30.tar.gz).

Il codice sorgente di DjVuLibre usato per la distribuzione è incluso anche in `vendor/djvulibre-3.5.30.tar.gz`.

Con Xcode e i suoi strumenti da riga di comando installati, da un terminale nella cartella del repository:

```sh
mkdir -p /tmp/lettore-djvu-sorgenti /tmp/lettore-djvu-motore
tar -xzf vendor/djvulibre-3.5.30.tar.gz -C /tmp/lettore-djvu-sorgenti --strip-components=1
cd /tmp/lettore-djvu-sorgenti
./configure --disable-shared --enable-static --disable-xmltools --prefix=/tmp/lettore-djvu-motore
make -j4
make install
cd -
DJVULIBRE_PREFIX=/tmp/lettore-djvu-motore ./build.sh
```

L'app compilata si trova in `build/Lettore DjVu.app`.
