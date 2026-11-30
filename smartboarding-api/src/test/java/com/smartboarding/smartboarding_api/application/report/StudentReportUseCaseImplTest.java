package com.smartboarding.smartboarding_api.application.report;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.membership.entity.RouteMember;
import com.smartboarding.smartboarding_api.domain.membership.port.out.RouteMemberRepositoryPort;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import com.smartboarding.smartboarding_api.domain.report.port.out.ReportRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import com.smartboarding.smartboarding_api.shared.exception.NotFoundException;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class StudentReportUseCaseImplTest {

    private static final ZoneId BRT = ZoneId.of("America/Sao_Paulo");
    private static final UUID ALUNO = UUID.randomUUID();
    private static final UUID ROTA_A = UUID.randomUUID();
    private static final UUID ROTA_B = UUID.randomUUID();

    @Mock ReportRepositoryPort reportRepository;
    @Mock RouteMemberRepositoryPort routeMemberRepository;

    /// 14/10/2026 10:00 em Brasília.
    private StudentReportUseCaseImpl useCase() {
        return useCaseEm(Instant.parse("2026-10-14T13:00:00Z"));
    }

    private StudentReportUseCaseImpl useCaseEm(Instant instante) {
        return new StudentReportUseCaseImpl(reportRepository, routeMemberRepository,
                Clock.fixed(instante, BRT));
    }

    private void membroDe(UUID... rotas) {
        when(routeMemberRepository.findAllByUserId(ALUNO)).thenReturn(Arrays.stream(rotas)
                .map(r -> RouteMember.builder().userId(ALUNO).routeId(r).build()).toList());
    }

    private Report relatorio(UUID rota, LocalDate data) {
        Report report = Report.builder().id(UUID.randomUUID())
                .dailyList(DailyList.builder().id(UUID.randomUUID()).date(data)
                        .route(Route.builder().id(rota).name("Rota").build()).build())
                .build();
        when(reportRepository.findById(report.getId())).thenReturn(Optional.of(report));
        return report;
    }

    @Test
    void listaSoDasRotasDoAlunoAPartirDeHojeMenos6() {
        membroDe(ROTA_A, ROTA_B);
        List<Report> esperado = List.of(relatorio(ROTA_A, LocalDate.of(2026, 10, 9)));
        when(reportRepository.findRecentByRoutes(any(), any())).thenReturn(esperado);

        assertThat(useCase().recentFor(ALUNO)).isEqualTo(esperado);
        verify(reportRepository).findRecentByRoutes(
                argThat(ids -> Set.copyOf(ids).equals(Set.of(ROTA_A, ROTA_B))),
                eq(LocalDate.of(2026, 10, 8)));
    }

    @Test
    void janelaUsaADataDeBrasilia() {
        membroDe(ROTA_A);

        useCaseEm(Instant.parse("2026-10-15T01:00:00Z")).recentFor(ALUNO);

        verify(reportRepository).findRecentByRoutes(any(), eq(LocalDate.of(2026, 10, 8)));
    }

    @Test
    void alunoSemRotaNaoConsultaORepositorio() {
        membroDe();

        assertThat(useCase().recentFor(ALUNO)).isEmpty();
        verify(reportRepository, never()).findRecentByRoutes(any(), any());
    }

    @Test
    void detalheDeRelatorioNaJanelaDaRotaDoAluno() {
        membroDe(ROTA_A);
        Report report = relatorio(ROTA_A, LocalDate.of(2026, 10, 8));

        assertThat(useCase().recentById(ALUNO, report.getId())).isSameAs(report);
    }

    @Test
    void detalheDeHojeMenos7Da404() {
        membroDe(ROTA_A);
        Report report = relatorio(ROTA_A, LocalDate.of(2026, 10, 7));

        assertThatThrownBy(() -> useCase().recentById(ALUNO, report.getId()))
                .isInstanceOf(NotFoundException.class);
    }

    @Test
    void detalheDeRotaQueNaoEDoAlunoDa404ComAMesmaMensagemDoInexistente() {
        membroDe(ROTA_A);
        Report deOutraRota = relatorio(ROTA_B, LocalDate.of(2026, 10, 14));
        UUID inexistente = UUID.randomUUID();
        when(reportRepository.findById(inexistente)).thenReturn(Optional.empty());

        var semAcesso = org.assertj.core.api.Assertions.catchThrowable(
                () -> useCase().recentById(ALUNO, deOutraRota.getId()));
        var naoExiste = org.assertj.core.api.Assertions.catchThrowable(
                () -> useCase().recentById(ALUNO, inexistente));

        assertThat(semAcesso).isInstanceOf(NotFoundException.class);
        assertThat(naoExiste).isInstanceOf(NotFoundException.class);
        assertThat(semAcesso.getMessage()).isEqualTo(naoExiste.getMessage());
    }
}
