package com.smartboarding.smartboarding_api.application.report;

import com.smartboarding.smartboarding_api.domain.membership.entity.RouteMember;
import com.smartboarding.smartboarding_api.domain.membership.port.out.RouteMemberRepositoryPort;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import com.smartboarding.smartboarding_api.domain.report.port.in.FindStudentReportsUseCase;
import com.smartboarding.smartboarding_api.domain.report.port.out.ReportRepositoryPort;
import com.smartboarding.smartboarding_api.shared.exception.NotFoundException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
public class StudentReportUseCaseImpl implements FindStudentReportsUseCase {

    /// Janela do aluno: 7 datas contando hoje (data da lista >= hoje − 6).
    static final int WINDOW_DAYS = 7;
    private static final String NOT_FOUND = "Relatório não encontrado.";

    private final ReportRepositoryPort reportRepository;
    private final RouteMemberRepositoryPort routeMemberRepository;
    private final Clock clock;

    public StudentReportUseCaseImpl(ReportRepositoryPort reportRepository,
                                    RouteMemberRepositoryPort routeMemberRepository,
                                    Clock clock) {
        this.reportRepository = reportRepository;
        this.routeMemberRepository = routeMemberRepository;
        this.clock = clock;
    }

    @Override
    @Transactional(readOnly = true)
    public List<Report> recentFor(UUID userId) {
        Set<UUID> rotas = rotasDe(userId);
        if (rotas.isEmpty()) {
            return List.of();
        }
        return reportRepository.findRecentByRoutes(rotas, inicioDaJanela());
    }

    @Override
    @Transactional(readOnly = true)
    public Report recentById(UUID userId, UUID reportId) {
        return reportRepository.findById(reportId)
                .filter(r -> rotasDe(userId).contains(r.getDailyList().getRoute().getId()))
                .filter(r -> !r.getDailyList().getDate().isBefore(inicioDaJanela()))
                .orElseThrow(() -> new NotFoundException(NOT_FOUND));
    }

    private Set<UUID> rotasDe(UUID userId) {
        return routeMemberRepository.findAllByUserId(userId).stream()
                .map(RouteMember::getRouteId)
                .collect(Collectors.toSet());
    }

    private LocalDate inicioDaJanela() {
        return LocalDate.now(clock).minusDays(WINDOW_DAYS - 1);
    }
}
