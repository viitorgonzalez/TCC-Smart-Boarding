package com.smartboarding.smartboarding_api.domain.vehicle.service;

import com.smartboarding.smartboarding_api.domain.list.entity.ListEntry;
import com.smartboarding.smartboarding_api.domain.list.entity.TripType;

import java.util.Collection;

/// Quantos lugares a frota precisa oferecer num dia.
///
/// O ônibus faz duas pernas (ida ao campus e volta), e quem marcou só uma
/// delas ocupa lugar só naquela perna. A frota precisa caber na perna mais
/// cheia:
///
///     max(idaEVolta + soIda, idaEVolta + soVolta)
///
/// Somar todos os inscritos superdimensiona: 30 "só ida" + 30 "só volta"
/// pedem 30 lugares, não 60.
public final class SeatDemand {

    private SeatDemand() {}

    public static int of(Collection<ListEntry> entries) {
        int idaEVolta = 0;
        int soIda = 0;
        int soVolta = 0;
        for (ListEntry entry : entries) {
            TripType tipo = entry.getTripType();
            if (tipo == TripType.TO_CAMPUS) soIda++;
            else if (tipo == TripType.FROM_CAMPUS) soVolta++;
            else idaEVolta++;
        }
        return idaEVolta + Math.max(soIda, soVolta);
    }
}
