/*
 * Copyright (C) 2025 MarcusPy827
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

namespace panel {
namespace utils {

XdgIconHandler::XdgIconHandler() : QQuickImageProvider(
    QQuickImageProvider::Pixmap) {
  LOG(INFO) << absl::StrCat("XdgIconHandler constructer invoked!!");
}

QPixmap XdgIconHandler::requestPixmap(const QString& id, QSize* size,
    const QSize& requested) {
  // Desktop files may name an icon file instead of a theme icon.
  QIcon icon = id.startsWith(QLatin1Char('/')) ? QIcon(id)
    : QIcon::fromTheme(id);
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

  // Symbolic icons come in whatever grey the theme drew them; the dock is
  // always dark, so monochrome ones are shown white. Icons with colour in
  // them, such as deepin's green battery, are kept as they are.
  if (id.endsWith(QLatin1String("-symbolic")) && !pixmap.isNull()) {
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
