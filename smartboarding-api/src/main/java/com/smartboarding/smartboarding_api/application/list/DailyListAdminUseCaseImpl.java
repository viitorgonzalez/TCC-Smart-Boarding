package com.smartboarding.smartboarding_api.application.list;

import com.smartboarding.smartboarding_api.domain.report.port.in.GenerateReportUseCase;
import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.list.port.in.ManageDailyListUseCase;
import com.smartboarding.smartboarding_api.domain.list.port.out.DailyListRepositoryPort;
import com.smartboarding.smartboarding_api.domain.list.port.out.ListEntryRepositoryPort;
import com.smartboarding.smartboarding_api.domain.report.port.out.ReportRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import com.smartboarding.smartboarding_api.domain.route.port.out.RouteRepositoryPort;
import com.smartboarding.smartboarding_api.domain.notification.port.in.PublishNotificationUseCase;
import com.smartboarding.smartboarding_api.shared.exception.BadRequestException;
import com.smartboarding.smartboarding_api.shared.exception.ConflictException;
import com.smartboarding.smartboarding_api.shared.exception.NotFoundException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

@Slf4j
@Service
public class DailyListAdminUseCaseImpl implements ManageDailyListUseCase {

    private final DailyListRepositoryPort dailyListRepository;
    private final ListEntryRepositoryPort listEntryRepository;
    private final ReportRepositoryPort reportRepository;
    private final RouteRepositoryPort routeRepository;
    private final PublishNotificationUseCase publishNotificationUseCase;
    private final GenerateReportUseCase generateReportUseCase;
    private final Clock clock;

    private static final int NOTICE_DURATION_HOURS = 24;

    public DailyListAdminUseCaseImpl(DailyListRepositoryPort dailyListRepository,
                                     ListEntryRepositoryPort listEntryRepository,
                                     ReportRepositoryPort reportRepository,
                                     RouteRepositoryPort routeRepository,
                                     PublishNotificationUseCase publishNotificationUseCase,
                                     GenerateReportUseCase generateReportUseCase,
                                     Clock clock) {
        this.dailyListRepository = dailyListRepository;
        this.listEntryRepository = listEntryRepository;
        this.reportRepository = reportRepository;
        this.routeRepository = routeRepository;
        this.publishNotificationUseCase = publishNotificationUseCase;
        this.generateReportUseCase = generateReportUseCase;
        this.clock = clock;
    }

    @Override
    @Transactional(readOnly = true)
    public List<DailyList> findByDate(LocalDate date) {
        return dailyListRepository.findAllByDate(date);
    }

    @Override
    @Transactional
    public DailyList create(UUID routeId, LocalDate date, String reason) {
        Route route = routeRepository.findById(routeId)
                .orElseThrow(() -> new NotFoundException("Rota não encontrada"));
        if (dailyListRepository.existsByRouteIdAndDate(routeId, date)) {
            throw new ConflictException("LIST_ALREADY_EXISTS",
                    "Já existe lista dessa rota para essa data.");
        }
        // Lista de hoje criada depois do horário de fechamento é abertura fora
        // do horário (seção 4.7.1): mesmo tratamento da reabertura.
        boolean foraDoHorario = isForaDoHorario(route, date);
        if (foraDoHorario) {
            exigirMotivo(reason);
        }
        DailyList created = dailyListRepository.save(DailyList.builder()
                .route(route)
                .date(date)
                .status(ListStatus.OPEN)
                .manualOverride(foraDoHorario)
                .build());
        if (foraDoHorario) {
            publishNotificationUseCase.publish("Lista aberta fora do horário", reason.trim(),
                    route.getId(), NOTICE_DURATION_HOURS, null);
        }
        log.info("Lista criada manualmente: {} em {}{}", route.getName(), date,
                foraDoHorario ? " (fora do horário)" : "");
        return created;
    }

    private boolean isForaDoHorario(Route route, LocalDate date) {
        LocalTime closeTime = route.getCloseTime();
        return closeTime != null
                && date.isEqual(LocalDate.now(clock))
                && !LocalTime.now(clock).isBefore(closeTime);
    }

    private static void exigirMotivo(String reason) {
        if (reason == null || reason.isBlank()) {
            throw new BadRequestException("REASON_REQUIRED",
                    "Explique o motivo — ele vai no aviso enviado aos alunos.");
        }
    }

    @Override
    @Transactional
    public DailyList setStatus(UUID listId, ListStatus status, String reason) {
        exigirMotivo(reason);
        DailyList list = dailyListRepository.findById(listId)
                .orElseThrow(() -> new NotFoundException("Lista não encontrada"));
        list.setStatus(status);
        list.setClosedAt(status == ListStatus.CLOSED ? LocalDateTime.now(clock) : null);
        list.setManualOverride(true);
        DailyList saved = dailyListRepository.save(list);
        if (status == ListStatus.CLOSED) {
            recalcularRelatorio(saved);
        }

        String title = status == ListStatus.CLOSED
                ? "Lista fechada antes do horário"
                : "Lista reaberta";
        publishNotificationUseCase.publish(title, reason.trim(),
                list.getRoute().getId(), NOTICE_DURATION_HOURS, null);
        return saved;
    }

    /// Todo fechamento gera ou recalcula o relatório (seção 4.6). Falhar aqui
    /// não desfaz o fechamento: mesmo padrão do scheduler.
    private void recalcularRelatorio(DailyList list) {
        try {
            generateReportUseCase.execute(list);
        } catch (Exception e) {
            log.error("Erro ao gerar relatório para lista {}: {}", list.getId(), e.getMessage());
        }
    }

    @Override
    @Transactional
    public void delete(UUID listId) {
        DailyList list = dailyListRepository.findById(listId)
                .orElseThrow(() -> new NotFoundException("Lista não encontrada"));

        if (reportRepository.findByDailyListId(listId).isPresent()) {
            throw new ConflictException("LIST_HAS_REPORT",
                    "Lista já tem relatório gerado e não pode ser apagada.");
        }

        listEntryRepository.deleteAllByDailyListId(listId);
        dailyListRepository.deleteById(listId);
        log.info("Lista {} apagada", listId);
    }
}
