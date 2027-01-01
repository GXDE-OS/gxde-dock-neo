// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#ifndef SRC_DOCK_PRIMARY_OUTPUT_H_
#define SRC_DOCK_PRIMARY_OUTPUT_H_

#include <QString>
#include <QtWaylandClient/QWaylandClientExtension>

#include "qwayland-kde-primary-output-v1.h"

namespace dock {

/**
 * @brief The primary output the Wayland compositor names. Wayland itself has
 *        none, and Qt calls its first screen the primary one.
 */
class PrimaryOutput
    : public QWaylandClientExtensionTemplate<PrimaryOutput>,
      public QtWayland::kde_primary_output_v1 {
  Q_OBJECT

 public:
  PrimaryOutput();
  ~PrimaryOutput() override;

  /// The name of the output, or empty while the compositor told none.
  QString Name() const { return name_; }

 signals:
  void NameChanged();

 protected:
  void kde_primary_output_v1_primary_output(const QString& name) override;

 private:
  QString name_;
};

}  // namespace dock

#endif  // SRC_DOCK_PRIMARY_OUTPUT_H_
