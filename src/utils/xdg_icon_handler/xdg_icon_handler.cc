/*
 * Copyright (C) 2027 CharOfString <root@charofstring.cc>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#include "absl/log/log.h"
#include "absl/log/check.h"
#include "absl/strings/str_format.h"
#include "absl/strings/str_cat.h"

#include "src/utils/xdg_icon_handler/xdg_icon_handler.h"

#include <QColor>
#include <QImage>
#include <QPainter>
#include <QUrl>

namespace panel {
namespace utils {

XdgIconHandler::XdgIconHandler() : QQuickImageProvider(
    QQuickImageProvider::Pixmap) {
  LOG(INFO) << absl::StrCat("XdgIconHandler constructer invoked!!");
}

QPixmap XdgIconHandler::requestPixmap(const QString& encoded_id, QSize* size,
    const QSize& requested) {
  // Image sources may arrive with characters such as '|' percent-encoded.
  const QString id = QUrl::fromPercentEncoding(encoded_id.toUtf8());
  // Desktop files may name an icon file instead of a theme icon. A list of
  // names split by '|' gives the ones to try after the first, and a colour
  // after '~', as in "camera-web-symbolic~f44336", paints the icon in it.
  QString names = id;
  QColor tint;
  if (const int at = id.lastIndexOf(QLatin1Char('~')); at >= 0) {
    tint = QColor(QLatin1Char('#') + id.mid(at + 1));
    names = id.left(at);
  }
  QIcon icon;
  QString name;
  for (const QString& candidate : names.split(QLatin1Char('|'))) {
    icon = candidate.startsWith(QLatin1Char('/')) ? QIcon(candidate)
      : QIcon::fromTheme(candidate);
    name = candidate;
    if (!icon.isNull()) break;
  }
  if (icon.isNull()) {
    icon = QIcon::fromTheme(QStringLiteral("application-x-desktop"));
  }
  int size_read = 48;
  if (requested.isValid() && requested.width() > 0) {
    size_read = requested.width();
  }

  if (size != nullptr) {
    *size = QSize(size_read, size_read);
  }

  QPixmap pixmap = icon.pixmap(size_read, size_read);

  if (tint.isValid() && !pixmap.isNull()) {
    QImage image = pixmap.toImage().convertToFormat(
        QImage::Format_ARGB32_Premultiplied);
    QPainter painter(&image);
    painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
    painter.fillRect(image.rect(), tint);
    painter.end();
    return QPixmap::fromImage(image);
  }

  // Symbolic icons come in whatever grey the theme drew them; the dock is
  // always dark, so monochrome ones are shown white. Icons with colour in
  // them, such as deepin's green battery, are kept as they are.
  if (name.endsWith(QLatin1String("-symbolic")) && !pixmap.isNull()) {
    QImage image = pixmap.toImage().convertToFormat(QImage::Format_ARGB32);
    int opaque = 0;
    int coloured = 0;
    for (int y = 0; y < image.height(); ++y) {
      const auto* line = reinterpret_cast<const QRgb*>(image.constScanLine(y));
      for (int x = 0; x < image.width(); ++x) {
        if (qAlpha(line[x]) < 64) {
          continue;
        }
        ++opaque;
        if (QColor(line[x]).hsvSaturation() > 64) {
          ++coloured;
        }
      }
    }
    if (opaque > 0 && coloured * 20 < opaque) {
      image = image.convertToFormat(QImage::Format_ARGB32_Premultiplied);
      QPainter painter(&image);
      painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
      painter.fillRect(image.rect(), Qt::white);
      painter.end();
      pixmap = QPixmap::fromImage(image);
    }
  }
  return pixmap;
}

}  // namespace utils
}  // namespace panel
