/*
 * This file is part of the Pico FIDO2 distribution (https://github.com/SirMonteiro/pico-fido2),
 * derived from Pico FIDO (https://github.com/polhenarejos/pico-fido).
 * Copyright (c) 2026 Pol Henarejos.
 * Copyright (c) 2026 SirMonteiro (workspace-root pico-keys-sdk include path for pico-fido2).
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Affero General Public License as published by
 * the Free Software Foundation, version 3.
 *
 * This program is distributed in the hope that it will be useful, but
 * WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
 * Affero General Public License for more details.
 *
 * You should have received a copy of the GNU Affero General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

#include "../../pico-keys-sdk/config/mldsa/mldsa_native_config.h"
#include <stdlib.h>

#define MLD_CONFIG_REDUCE_RAM
#define MLD_CONFIG_CUSTOM_ALLOC_FREE
#define MLD_CUSTOM_ALLOC(v, T, N) T *v = (T *)calloc((N), sizeof(T))
#define MLD_CUSTOM_FREE(v, T, N) free(v)
