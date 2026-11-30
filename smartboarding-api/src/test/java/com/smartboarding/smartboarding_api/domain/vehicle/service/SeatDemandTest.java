package com.smartboarding.smartboarding_api.domain.vehicle.service;

import com.smartboarding.smartboarding_api.domain.list.entity.ListEntry;
import com.smartboarding.smartboarding_api.domain.list.entity.TripType;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class SeatDemandTest {

    private static List<ListEntry> inscritos(int idaEVolta, int soIda, int soVolta) {
        var entries = new ArrayList<ListEntry>();
        for (int i = 0; i < idaEVolta; i++) entries.add(ListEntry.builder().tripType(TripType.ROUND_TRIP).build());
        for (int i = 0; i < soIda; i++) entries.add(ListEntry.builder().tripType(TripType.TO_CAMPUS).build());
        for (int i = 0; i < soVolta; i++) entries.add(ListEntry.builder().tripType(TripType.FROM_CAMPUS).build());
        return entries;
    }

    @Test
    void semInscritosNaoPedeLugar() {
        assertThat(SeatDemand.of(List.of())).isZero();
    }

    @Test
    void soIdaEVoltaContaUmaVezCada() {
        assertThat(SeatDemand.of(inscritos(10, 0, 0))).isEqualTo(10);
    }

    @Test
    void idaEVoltaSeparadasDimensionamPeloMaiorSentido() {
        // 30 so vao e 30 so voltam: em cada perna do dia o onibus leva 30, nao 60.
        assertThat(SeatDemand.of(inscritos(0, 30, 30))).isEqualTo(30);
    }

    @Test
    void somaIdaEVoltaComOSentidoMaisCheio() {
        assertThat(SeatDemand.of(inscritos(5, 3, 8))).isEqualTo(13);
    }
}
