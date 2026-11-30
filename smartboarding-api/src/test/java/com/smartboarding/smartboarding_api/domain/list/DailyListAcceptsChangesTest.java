package com.smartboarding.smartboarding_api.domain.list;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.time.LocalTime;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Regra única de "a lista aceita entrada agora": a mesma decide a recusa do
 * use case e o campo {@code acceptingEntries} que o app lê.
 */
class DailyListAcceptsChangesTest {

    private static final LocalDate HOJE = LocalDate.of(2026, 10, 14);
    private static final LocalTime FECHA = LocalTime.of(16, 0);

    private static DailyList lista(ListStatus status, LocalDate data, boolean manualOverride) {
        Route rota = Route.builder().name("Rota X").openTime(LocalTime.MIDNIGHT).closeTime(FECHA).build();
        return DailyList.builder().route(rota).date(data).status(status)
                .manualOverride(manualOverride).build();
    }

    @Test
    void abertaAntesDoHorarioAceita() {
        assertThat(lista(ListStatus.OPEN, HOJE, false).acceptsChangesAt(HOJE, LocalTime.of(15, 59))).isTrue();
    }

    @Test
    void abertaDepoisDoHorarioNaoAceita() {
        assertThat(lista(ListStatus.OPEN, HOJE, false).acceptsChangesAt(HOJE, FECHA)).isFalse();
    }

    /** Reaberta pelo admin depois do horário (monografia 4.7.1). */
    @Test
    void reabertaDepoisDoHorarioAceita() {
        DailyList fechada = lista(ListStatus.CLOSED, HOJE, false);
        fechada.setStatus(ListStatus.OPEN);
        fechada.setManualOverride(true);

        assertThat(fechada.acceptsChangesAt(HOJE, LocalTime.of(17, 0))).isTrue();
    }

    /** Criada pelo admin depois do horário: nasce OPEN com manualOverride, como o create a monta. */
    @Test
    void criadaForaDoHorarioAceita() {
        assertThat(lista(ListStatus.OPEN, HOJE, true).acceptsChangesAt(HOJE, LocalTime.of(17, 0))).isTrue();
    }

    @Test
    void overrideNaoValeEmOutroDia() {
        assertThat(lista(ListStatus.OPEN, HOJE.minusDays(1), true).acceptsChangesAt(HOJE, LocalTime.of(10, 0)))
                .isFalse();
    }

    @Test
    void overrideNaoReabreListaFechada() {
        assertThat(lista(ListStatus.CLOSED, HOJE, true).acceptsChangesAt(HOJE, LocalTime.of(10, 0))).isFalse();
    }
}
