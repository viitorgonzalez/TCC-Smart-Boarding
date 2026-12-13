package com.smartboarding.smartboarding_api;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.list.port.in.ManageDailyListUseCase;
import com.smartboarding.smartboarding_api.domain.list.port.out.DailyListRepositoryPort;
import com.smartboarding.smartboarding_api.domain.passwordreset.port.out.PasswordResetRepositoryPort;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import com.smartboarding.smartboarding_api.domain.report.port.out.ReportRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import com.smartboarding.smartboarding_api.domain.route.port.out.RouteRepositoryPort;
import com.smartboarding.smartboarding_api.domain.user.entity.Role;
import com.smartboarding.smartboarding_api.domain.user.entity.User;
import com.smartboarding.smartboarding_api.domain.user.port.out.UserRepositoryPort;
import com.smartboarding.smartboarding_api.domain.vehicle.port.out.VehicleRepositoryPort;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

/// Comportamentos que só aparecem com o PostgreSQL de verdade (configuração
/// padrão, sem o seed). Cada caso abaixo era um teste próprio; o teste único
/// chama todos em sequência, e cada caso cria os próprios dados (nomes e
/// e-mails aleatórios), então um não depende do outro.
@Testcontainers
@SpringBootTest
class PersistenceIT {

    @Container
    @ServiceConnection
    static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");

    /// Só o caso do fechamento usa: faz a geração do relatório falhar.
    @MockitoBean VehicleRepositoryPort vehicleRepository;

    @Autowired UserRepositoryPort userRepository;
    @Autowired PasswordResetRepositoryPort passwordResetRepository;
    @Autowired RouteRepositoryPort routeRepository;
    @Autowired DailyListRepositoryPort dailyListRepository;
    @Autowired ReportRepositoryPort reportRepository;
    @Autowired ManageDailyListUseCase manageDailyListUseCase;

    @Test
    void comportamentosQueDependemDoPostgres() {
        usuarioNovoNasceComDataDeCriacao();
        contaSemSenha_comoAQueVemDoGoogle_tambemGanhaData();
        invalidarPedidosAbreAPropriaTransacao();
        consultaDoAlunoRespeitaRotaJanelaEOrdem();
        relatorioRecalculadoNaoPulaParaOTopo();
        falhaAoGerarRelatorioNaoDesfazOFechamentoManual();
    }

    // ── Usuário: o @CreationTimestamp é comportamento do Hibernate no INSERT,
    //    e um teste com mock passaria mesmo sem ele.

    private void usuarioNovoNasceComDataDeCriacao() {
        User salvo = userRepository.save(User.builder()
                .fullName("Aluno de Teste")
                .email("criado-" + UUID.randomUUID() + "@teste.com")
                .role(Role.STUDENT)
                .build());

        assertThat(salvo.getCreatedAt()).isNotNull();
    }

    private void contaSemSenha_comoAQueVemDoGoogle_tambemGanhaData() {
        User salvo = userRepository.save(User.builder()
                .fullName("Conta Google")
                .email("google-" + UUID.randomUUID() + "@gmail.com")
                .role(Role.STUDENT)
                .password(null)
                .build());

        assertThat(salvo.getPassword()).isNull();
        assertThat(salvo.getCreatedAt()).isNotNull();
    }

    // ── Recuperação de senha.

    private void invalidarPedidosAbreAPropriaTransacao() {
        assertThatCode(() -> passwordResetRepository.invalidateAllForUser(UUID.randomUUID(), LocalDateTime.now()))
                .doesNotThrowAnyException();
    }

    // ── Relatórios: a ordenação por `dailyList.date` atravessa o relacionamento
    //    no JPQL, e um caminho errado só estoura na consulta.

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

    private void consultaDoAlunoRespeitaRotaJanelaEOrdem() {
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

    private void relatorioRecalculadoNaoPulaParaOTopo() {
        Route route = rota("Rota IT");
        Report antigo = relatorio(route, LocalDate.of(2026, 10, 12));
        Report recente = relatorio(route, LocalDate.of(2026, 10, 13));
        antigo.setGeneratedAt(LocalDateTime.of(2030, 1, 1, 0, 0));
        reportRepository.save(antigo);

        var pagina = reportRepository.findAll(PageRequest.of(0, 20, Sort.by(
                Sort.Order.desc("dailyList.date"), Sort.Order.asc("dailyList.route.name"))));
        var ids = pagina.getContent().stream().map(Report::getId).toList();

        assertThat(ids.indexOf(recente.getId())).isLessThan(ids.indexOf(antigo.getId()));
    }

    // ── Fechamento: precisa dos proxies transacionais de verdade. Uma exceção
    //    que atravessa o @Transactional do relatório marcaria a transação do
    //    fechamento como rollback-only, e o try/catch de quem chama não salvaria
    //    o fechamento. Com mocks no lugar do use case de relatório, isso nunca aparece.

    private void falhaAoGerarRelatorioNaoDesfazOFechamentoManual() {
        when(vehicleRepository.findAllByRouteId(any())).thenThrow(new IllegalStateException("frota fora"));
        try {
            Route route = rota("Rota IT");
            DailyList list = dailyListRepository.save(DailyList.builder()
                    .route(route).date(LocalDate.now()).status(ListStatus.OPEN).build());

            manageDailyListUseCase.setStatus(list.getId(), ListStatus.CLOSED, "Ônibus quebrou");

            assertThat(dailyListRepository.findById(list.getId()).orElseThrow().getStatus())
                    .isEqualTo(ListStatus.CLOSED);
        } finally {
            Mockito.reset(vehicleRepository);
        }
    }
}
