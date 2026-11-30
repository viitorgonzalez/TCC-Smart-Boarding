package com.smartboarding.smartboarding_api.infrastructure.persistence.report;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.list.port.out.DailyListRepositoryPort;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import com.smartboarding.smartboarding_api.domain.report.port.out.ReportRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import com.smartboarding.smartboarding_api.domain.route.port.out.RouteRepositoryPort;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/// Precisa de banco de verdade: a ordenação por `dailyList.date` atravessa o
/// relacionamento no JPQL, e um caminho errado só estoura na consulta.
@Testcontainers
@SpringBootTest
class ReportRepositoryAdapterIT {

    @Container
    @ServiceConnection
    static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");

    @Autowired RouteRepositoryPort routeRepository;
    @Autowired DailyListRepositoryPort dailyListRepository;
    @Autowired ReportRepositoryPort reportRepository;

    private Report relatorio(Route route, LocalDate data) {
        DailyList list = dailyListRepository.save(DailyList.builder()
                .route(route).date(data).status(ListStatus.CLOSED).build());
        return reportRepository.save(Report.builder().dailyList(list)
                .totalEntries(1).snapshotData("[]").proposedVehicles("[]").build());
    }

    private Route rota(String nome) {
        return routeRepository.save(Route.builder()
                .name(nome + " " + UUID.randomUUID()).isActive(true)
                .openTime(LocalTime.MIDNIGHT).closeTime(LocalTime.of(16, 0)).build());
    }

    @Test
    void consultaDoAlunoRespeitaRotaJanelaEOrdem() {
        Route a = rota("A");
        Route b = rota("B");
        Report aNaJanela = relatorio(a, LocalDate.of(2026, 10, 8));
        relatorio(a, LocalDate.of(2026, 10, 7));
        Report bNaJanela = relatorio(b, LocalDate.of(2026, 10, 10));

        var soA = reportRepository.findRecentByRoutes(java.util.List.of(a.getId()), LocalDate.of(2026, 10, 8));
        var aEB = reportRepository.findRecentByRoutes(
                java.util.List.of(a.getId(), b.getId()), LocalDate.of(2026, 10, 8));

        assertThat(soA).extracting(Report::getId).containsExactly(aNaJanela.getId());
        assertThat(aEB).extracting(Report::getId).containsExactly(bNaJanela.getId(), aNaJanela.getId());
        assertThat(aEB.get(0).getDailyList().getRoute().getName()).startsWith("B ");
    }

    @Test
    void relatorioRecalculadoNaoPulaParaOTopo() {
        Route route = routeRepository.save(Route.builder()
                .name("Rota IT " + UUID.randomUUID()).isActive(true)
                .openTime(LocalTime.MIDNIGHT).closeTime(LocalTime.of(16, 0)).build());
        Report antigo = relatorio(route, LocalDate.of(2026, 10, 12));
        Report recente = relatorio(route, LocalDate.of(2026, 10, 13));
        antigo.setGeneratedAt(LocalDateTime.of(2030, 1, 1, 0, 0));
        reportRepository.save(antigo);

        var pagina = reportRepository.findAll(PageRequest.of(0, 20, Sort.by(
                Sort.Order.desc("dailyList.date"), Sort.Order.asc("dailyList.route.name"))));

        var ids = pagina.getContent().stream().map(Report::getId).toList();
        assertThat(ids.indexOf(recente.getId())).isLessThan(ids.indexOf(antigo.getId()));
    }
}
