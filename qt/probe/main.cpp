#include <QGuiApplication>
#include <QImageReader>
#include <QMediaPlayer>
#include <QDebug>

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    if (!QImageReader::supportedImageFormats().contains("webp")) {
        qCritical() << "Qt imageformats WebP plugin is unavailable";
        return 1;
    }
    QMediaPlayer player;
    if (!player.isAvailable()) {
        qCritical() << "Qt Multimedia backend is unavailable";
        return 1;
    }
    return 0;
}
