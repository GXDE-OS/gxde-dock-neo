// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2027 CharOfString <root@charofstring.cc>

#include "src/dock/primary_output.h"

namespace dock {

PrimaryOutput::PrimaryOutput()
    : QWaylandClientExtensionTemplate<PrimaryOutput>(2) {}

PrimaryOutput::~PrimaryOutput() {
  // The destroy request is new in version 2.
  if (isActive()
      && kde_primary_output_v1_get_version(object())
        >= KDE_PRIMARY_OUTPUT_V1_DESTROY_SINCE_VERSION) {
    destroy();
  }
}

void PrimaryOutput::kde_primary_output_v1_primary_output(const QString& name) {
  if (name == name_) {
    return;
  }
  name_ = name;
  emit NameChanged();
}

}  // namespace dock
