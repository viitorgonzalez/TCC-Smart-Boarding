package com.smartboarding.smartboarding_api.infrastructure.web.report;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

class StudentReportAssemblerTest {

    private final StudentReportAssembler assembler = new StudentReportAssembler();

    static Report relatorio(String snapshot, String veiculos, int total) {
        return Report.builder().id(UUID.randomUUID()).totalEntries(total)
                .snapshotData(snapshot).proposedVehicles(veiculos).capacityShortfall(0)
                .dailyList(DailyList.builder().id(UUID.randomUUID()).date(LocalDate.of(2026, 10, 14))
                        .route(Route.builder().id(UUID.randomUUID()).name("Rota Universitária").build())
                        .build())
                .build();
    }

    private static String passageiro(String nome, String tipo, boolean admin) {
        return "{\"id\":\"" + UUID.randomUUID() + "\",\"fullName\":\"" + nome
                + "\",\"email\":\"" + nome.toLowerCase() + "@edu.unifor.br\",\"tripType\":\"" + tipo
                + "\",\"addedByAdmin\":\"" + admin + "\"}";
    }

    @Test
    void contaPorDirecao() {
        String snapshot = "[" + String.join(",",
                passageiro("Ana", "ROUND_TRIP", false), passageiro("Bia", "ROUND_TRIP", false),
                passageiro("Caio", "TO_CAMPUS", false), passageiro("Davi", "FROM_CAMPUS", false)) + "]";

        var detalhe = assembler.detail(relatorio(snapshot, "[]", 4));

        assertThat(detalhe.roundTrip()).isEqualTo(2);
        assertThat(detalhe.toCampus()).isEqualTo(1);
        assertThat(detalhe.fromCampus()).isEqualTo(1);
        assertThat(detalhe.passengers()).extracting(p -> p.fullName())
                .containsExactly("Ana", "Bia", "Caio", "Davi");
    }

    @Test
    void marcaIncluidoPeloAdmin() {
        var detalhe = assembler.detail(relatorio(
                "[" + passageiro("Ana", "ROUND_TRIP", true) + "]", "[]", 1));

        assertThat(detalhe.passengers().get(0).addedByAdmin()).isTrue();
        assertThat(detalhe.passengers().get(0).tripType()).isEqualTo("ROUND_TRIP");
    }

    @Test
    void snapshotInvalidoViraListaVazia() {
        var detalhe = assembler.detail(relatorio("{", "{", 3));

        assertThat(detalhe.passengers()).isEmpty();
        assertThat(detalhe.proposedVehicles()).isEmpty();
        assertThat(detalhe.roundTrip() + detalhe.toCampus() + detalhe.fromCampus()).isZero();
        assertThat(detalhe.totalEntries()).isEqualTo(3);
    }

    @Test
    void campoFaltandoNaoQuebra() {
        var detalhe = assembler.detail(relatorio(
                "[{\"fullName\":\"Ana\",\"tripType\":\"VOO\"},{\"fullName\":\"Bia\"}]", null, 2));

        assertThat(detalhe.passengers()).extracting(p -> p.addedByAdmin()).containsExactly(false, false);
        assertThat(detalhe.roundTrip() + detalhe.toCampus() + detalhe.fromCampus()).isZero();
        assertThat(detalhe.proposedVehicles()).isEmpty();
    }

    @Test
    void veiculosPropostosViramLista() {
        var detalhe = assembler.detail(relatorio("[]",
                "[{\"label\":\"Van 01\",\"capacity\":\"15\"}]", 0));

        assertThat(detalhe.proposedVehicles()).hasSize(1);
        assertThat(detalhe.proposedVehicles().get(0).label()).isEqualTo("Van 01");
        assertThat(detalhe.proposedVehicles().get(0).capacity()).isEqualTo(15);
    }

    @Test
    void resumoTemDataRotaETotal() {
        var resumo = assembler.summary(relatorio("[]", "[]", 5));

        assertThat(resumo.listDate()).isEqualTo(LocalDate.of(2026, 10, 14));
        assertThat(resumo.routeName()).isEqualTo("Rota Universitária");
        assertThat(resumo.totalEntries()).isEqualTo(5);
    }
}
