package com.smartboarding.smartboarding_api.application.list;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.list.port.out.DailyListRepositoryPort;
import com.smartboarding.smartboarding_api.domain.list.port.out.ListEntryRepositoryPort;
import com.smartboarding.smartboarding_api.domain.notification.port.in.PublishNotificationUseCase;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import com.smartboarding.smartboarding_api.domain.report.port.out.ReportRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import com.smartboarding.smartboarding_api.domain.route.port.out.RouteRepositoryPort;
import com.smartboarding.smartboarding_api.shared.exception.BadRequestException;
import com.smartboarding.smartboarding_api.shared.exception.ConflictException;
import com.smartboarding.smartboarding_api.shared.exception.NotFoundException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class DailyListAdminUseCaseImplTest {

    private static final UUID ROUTE = UUID.randomUUID();
    private static final LocalDate HOJE = LocalDate.of(2026, 9, 9);
    private static final LocalDateTime AGORA = LocalDateTime.of(2026, 9, 9, 14, 30);

    @Mock DailyListRepositoryPort dailyListRepository;
    @Mock ListEntryRepositoryPort listEntryRepository;
    @Mock ReportRepositoryPort reportRepository;
    @Mock RouteRepositoryPort routeRepository;
    @Mock PublishNotificationUseCase publishNotificationUseCase;
    @Mock com.smartboarding.smartboarding_api.domain.report.port.in.GenerateReportUseCase generateReportUseCase;

    private DailyListAdminUseCaseImpl useCase;
    private Route route;

    @BeforeEach
    void setUp() {
        useCase = new DailyListAdminUseCaseImpl(dailyListRepository, listEntryRepository,
                reportRepository, routeRepository, publishNotificationUseCase,
                generateReportUseCase, Clock.fixed(AGORA.toInstant(ZoneOffset.UTC), ZoneOffset.UTC));
        route = Route.builder().id(ROUTE).name("Rota Universitária")
                .closeTime(java.time.LocalTime.of(16, 0)).build();
        when(routeRepository.findById(ROUTE)).thenReturn(Optional.of(route));
        when(dailyListRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(dailyListRepository.existsByRouteIdAndDate(any(), any())).thenReturn(false);
        when(reportRepository.findByDailyListId(any())).thenReturn(Optional.empty());
    }

    private DailyList lista(ListStatus status) {
        DailyList list = DailyList.builder().id(UUID.randomUUID()).route(route)
                .date(HOJE).status(status).build();
        when(dailyListRepository.findById(list.getId())).thenReturn(Optional.of(list));
        return list;
    }

    @Test
    void findByDateRepassaAData() {
        var listas = List.of(DailyList.builder().build());
        when(dailyListRepository.findAllByDate(HOJE)).thenReturn(listas);

        assertThat(useCase.findByDate(HOJE)).isEqualTo(listas);
    }

    // Caso do teste criacaoDaListaPeloAdmin().
    private void criarListaNasceAberta() {
        DailyList created = useCase.create(ROUTE, HOJE, null);

        assertThat(created.getStatus()).isEqualTo(ListStatus.OPEN);
        assertThat(created.getRoute()).isSameAs(route);
        assertThat(created.getDate()).isEqualTo(HOJE);
    }

    // Caso do teste criacaoDaListaPeloAdmin().
    private void criarListaDeHojeDepoisDoHorarioExigeMotivo() {
        route.setCloseTime(java.time.LocalTime.of(14, 0));

        for (String semMotivo : new String[] {null, "   "}) {
            assertThatThrownBy(() -> useCase.create(ROUTE, HOJE, semMotivo))
                    .isInstanceOf(com.smartboarding.smartboarding_api.shared.exception.BadRequestException.class)
                    .hasFieldOrPropertyWithValue("code", "REASON_REQUIRED");
        }
        verify(dailyListRepository, never()).save(any());
        verify(publishNotificationUseCase, never()).publish(any(), any(), any(), any(), any());
    }

    // Caso do teste criacaoDaListaPeloAdmin().
    private void criarListaDeHojeDepoisDoHorarioMarcaOverrideEAvisa() {
        route.setCloseTime(java.time.LocalTime.of(14, 0));

        DailyList created = useCase.create(ROUTE, HOJE, " Ônibus extra ");

        assertThat(created.getStatus()).isEqualTo(ListStatus.OPEN);
        assertThat(created.isManualOverride()).isTrue();
        verify(publishNotificationUseCase).publish(eq("Lista aberta fora do horário"),
                eq("Ônibus extra"), eq(ROUTE), eq(24), eq(null));
    }

    // Caso do teste criacaoDaListaPeloAdmin().
    private void criarListaDeHojeAntesDoHorarioContinuaComoAntes() {
        DailyList created = useCase.create(ROUTE, HOJE, null);

        assertThat(created.isManualOverride()).isFalse();
        verify(publishNotificationUseCase, never()).publish(any(), any(), any(), any(), any());
    }

    // Caso do teste criacaoDaListaPeloAdmin().
    private void criarListaDeOutroDiaNaoPedeMotivo() {
        route.setCloseTime(java.time.LocalTime.of(14, 0));

        DailyList created = useCase.create(ROUTE, HOJE.plusDays(1), null);

        assertThat(created.isManualOverride()).isFalse();
        verify(publishNotificationUseCase, never()).publish(any(), any(), any(), any(), any());
    }

    // Caso do teste criacaoDaListaPeloAdmin().
    private void criarEmRotaInexistenteEstoura() {
        UUID desconhecida = UUID.randomUUID();
        when(routeRepository.findById(desconhecida)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> useCase.create(desconhecida, HOJE, null))
                .isInstanceOf(NotFoundException.class);
    }

    // Caso do teste criacaoDaListaPeloAdmin().
    private void segundaListaDaMesmaRotaNoMesmoDiaEBloqueada() {
        when(dailyListRepository.existsByRouteIdAndDate(ROUTE, HOJE)).thenReturn(true);

        assertThatThrownBy(() -> useCase.create(ROUTE, HOJE, null))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("Já existe lista");

        verify(dailyListRepository, never()).save(any());
    }

    @Test
    void fecharManualmenteAvisaOsAlunosComOMotivo() {
        DailyList list = lista(ListStatus.OPEN);

        DailyList saved = useCase.setStatus(list.getId(), ListStatus.CLOSED, "  Ônibus quebrou  ");

        assertThat(saved.getStatus()).isEqualTo(ListStatus.CLOSED);
        assertThat(saved.getClosedAt()).isEqualTo(AGORA);
        assertThat(saved.isManualOverride()).isTrue();
        verify(publishNotificationUseCase).publish(eq("Lista fechada antes do horário"),
                eq("Ônibus quebrou"), eq(ROUTE), eq(24), eq(null));
    }

    @Test
    void fechamentoManualGeraORelatorio() {
        DailyList list = lista(ListStatus.OPEN);

        DailyList saved = useCase.setStatus(list.getId(), ListStatus.CLOSED, "Ônibus quebrou");

        verify(generateReportUseCase).execute(saved);
    }

    @Test
    void reaberturaNaoMexeNoRelatorio() {
        DailyList list = lista(ListStatus.CLOSED);

        useCase.setStatus(list.getId(), ListStatus.OPEN, "Ônibus consertado");

        verify(generateReportUseCase, never()).execute(any());
    }

    @Test
    void falhaAoGerarRelatorioNaoDesfazOFechamento() {
        DailyList list = lista(ListStatus.OPEN);
        when(generateReportUseCase.execute(any())).thenThrow(new IllegalStateException("banco fora"));

        DailyList saved = useCase.setStatus(list.getId(), ListStatus.CLOSED, "Ônibus quebrou");

        assertThat(saved.getStatus()).isEqualTo(ListStatus.CLOSED);
        verify(publishNotificationUseCase).publish(eq("Lista fechada antes do horário"),
                eq("Ônibus quebrou"), eq(ROUTE), eq(24), eq(null));
    }

    @Test
    void reabrirLimpaOFechamentoEAvisa() {
        DailyList list = lista(ListStatus.CLOSED);
        list.setClosedAt(LocalDateTime.of(2026, 9, 9, 6, 0));

        DailyList saved = useCase.setStatus(list.getId(), ListStatus.OPEN, "Ônibus consertado");

        assertThat(saved.getStatus()).isEqualTo(ListStatus.OPEN);
        assertThat(saved.getClosedAt()).isNull();
        verify(publishNotificationUseCase).publish(eq("Lista reaberta"),
                eq("Ônibus consertado"), eq(ROUTE), eq(24), eq(null));
    }

    @Test
    void mudarStatusSemMotivoERecusado() {
        DailyList list = lista(ListStatus.OPEN);

        assertThatThrownBy(() -> useCase.setStatus(list.getId(), ListStatus.CLOSED, "   "))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("motivo");

        assertThatThrownBy(() -> useCase.setStatus(list.getId(), ListStatus.CLOSED, null))
                .isInstanceOf(BadRequestException.class);

        verify(dailyListRepository, never()).save(any());
        verify(publishNotificationUseCase, never()).publish(any(), any(), any(), any(), any());
    }

    @Test
    void mudarStatusDeListaInexistenteEstoura() {
        UUID id = UUID.randomUUID();
        when(dailyListRepository.findById(id)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> useCase.setStatus(id, ListStatus.CLOSED, "motivo"))
                .isInstanceOf(NotFoundException.class);
    }

    // Caso do teste remocaoDaLista().
    private void apagarListaRemoveOsInscritosJunto() {
        DailyList list = lista(ListStatus.OPEN);

        useCase.delete(list.getId());

        verify(listEntryRepository).deleteAllByDailyListId(list.getId());
        verify(dailyListRepository).deleteById(list.getId());
    }

    // Caso do teste remocaoDaLista().
    private void listaComRelatorioNaoPodeSerApagada() {
        DailyList list = lista(ListStatus.CLOSED);
        when(reportRepository.findByDailyListId(list.getId()))
                .thenReturn(Optional.of(Report.builder().build()));

        assertThatThrownBy(() -> useCase.delete(list.getId()))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("relatório");

        verify(listEntryRepository, never()).deleteAllByDailyListId(any());
        verify(dailyListRepository, never()).deleteById(any());
    }

    // Caso do teste remocaoDaLista().
    private void apagarListaInexistenteEstoura() {
        UUID id = UUID.randomUUID();
        when(dailyListRepository.findById(id)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> useCase.delete(id)).isInstanceOf(NotFoundException.class);
    }

    @Test
    void criacaoDaListaPeloAdmin() throws Exception {
        criarListaNasceAberta();
        novoCaso();
        criarListaDeHojeDepoisDoHorarioExigeMotivo();
        novoCaso();
        criarListaDeHojeDepoisDoHorarioMarcaOverrideEAvisa();
        novoCaso();
        criarListaDeHojeAntesDoHorarioContinuaComoAntes();
        novoCaso();
        criarListaDeOutroDiaNaoPedeMotivo();
        novoCaso();
        criarEmRotaInexistenteEstoura();
        novoCaso();
        segundaListaDaMesmaRotaNoMesmoDiaEBloqueada();
    }

    @Test
    void remocaoDaLista() throws Exception {
        apagarListaRemoveOsInscritosJunto();
        novoCaso();
        listaComRelatorioNaoPodeSerApagada();
        novoCaso();
        apagarListaInexistenteEstoura();
    }

    /** Volta ao estado de um teste novo: o caso seguinte não herda mocks nem estado. */
    private void novoCaso() throws Exception {
        org.mockito.Mockito.reset(dailyListRepository, listEntryRepository, reportRepository, routeRepository, publishNotificationUseCase, generateReportUseCase);
        setUp();
    }
}
