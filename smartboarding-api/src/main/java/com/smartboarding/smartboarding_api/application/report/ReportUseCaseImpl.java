package com.smartboarding.smartboarding_api.application.report;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListEntry;
import com.smartboarding.smartboarding_api.domain.list.port.out.ListEntryRepositoryPort;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;
import com.smartboarding.smartboarding_api.domain.report.port.in.FindReportUseCase;
import com.smartboarding.smartboarding_api.domain.report.port.in.GenerateReportUseCase;
import com.smartboarding.smartboarding_api.domain.report.port.out.ReportRepositoryPort;
import com.smartboarding.smartboarding_api.shared.exception.NotFoundException;
import com.smartboarding.smartboarding_api.domain.vehicle.port.out.VehicleRepositoryPort;
import com.smartboarding.smartboarding_api.domain.vehicle.service.SeatDemand;
import com.smartboarding.smartboarding_api.domain.vehicle.service.VehicleAllocator;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Slf4j
@Service
public class ReportUseCaseImpl implements FindReportUseCase, GenerateReportUseCase {

    private final ReportRepositoryPort reportRepository;
    private final ListEntryRepositoryPort listEntryRepository;
    private final ObjectMapper objectMapper;
    private final VehicleRepositoryPort vehicleRepository;
    private final Clock clock;

    public ReportUseCaseImpl(ReportRepositoryPort reportRepository,
                             ListEntryRepositoryPort listEntryRepository,
                             ObjectMapper objectMapper,
                             VehicleRepositoryPort vehicleRepository,
                             Clock clock) {
        this.reportRepository = reportRepository;
        this.listEntryRepository = listEntryRepository;
        this.objectMapper = objectMapper;
        this.vehicleRepository = vehicleRepository;
        this.clock = clock;
    }

    @Override
    public Page<Report> findAll(Pageable pageable) {
        return reportRepository.findAll(pageable);
    }

    @Override
    public Report findById(UUID id) {
        return reportRepository.findById(id)
                .orElseThrow(() -> new NotFoundException("Relatório não encontrado com ID: " + id));
    }

    /// Gera o relatório da lista ou, se ele já existe, recalcula o MESMO
    /// registro a partir das inscrições ativas (um relatório por lista).
    /// Roda em todo fechamento e quando o admin inclui alguém numa lista já
    /// fechada; não há edição manual.
    ///
    /// `noRollbackFor`: quem chama (fechamento, inclusão) roda numa transação
    /// própria e trata a falha do relatório com try/catch. Sem isso, a exceção
    /// atravessando este proxy marcaria aquela transação como rollback-only e
    /// o fechamento seria desfeito no commit (PersistenceIT, caso falhaAoGerarRelatorioNaoDesfazOFechamentoManual).
    /// O único write daqui é o save final, então não sobra relatório pela metade.
    @Override
    @Transactional(noRollbackFor = RuntimeException.class)
    public Report execute(DailyList dailyList) {
        List<ListEntry> entries = listEntryRepository.findAllByDailyListIdAndIsActiveTrue(dailyList.getId());
        var allocation = VehicleAllocator.allocate(
                vehicleRepository.findAllByRouteId(dailyList.getRoute().getId()), SeatDemand.of(entries));

        var existing = reportRepository.findByDailyListId(dailyList.getId());
        Report report = existing.orElseGet(() -> Report.builder().dailyList(dailyList).build());
        report.setTotalEntries(entries.size());
        report.setSnapshotData(snapshotJson(entries));
        report.setProposedVehicles(proposedJson(allocation));
        report.setCapacityShortfall(allocation.shortfall());
        if (existing.isPresent()) {
            report.setGeneratedAt(LocalDateTime.now(clock));
        }

        Report saved = reportRepository.save(report);
        log.info("Relatório {} para lista {} com {} inscritos",
                existing.isPresent() ? "recalculado" : "gerado", dailyList.getId(), entries.size());
        return saved;
    }

    private String snapshotJson(List<ListEntry> entries) {
        List<Map<String, String>> snapshot = entries.stream()
                .map(e -> Map.of(
                        "id", e.getUser().getId().toString(),
                        "fullName", e.getUser().getFullName(),
                        "email", e.getUser().getEmail(),
                        "tripType", e.getTripType().name(),
                        "addedByAdmin", String.valueOf(e.isAddedByAdmin())
                ))
                .toList();
        try {
            return objectMapper.writeValueAsString(snapshot);
        } catch (JsonProcessingException ex) {
            log.error("Erro ao serializar snapshot do relatório: {}", ex.getMessage());
            return "[]";
        }
    }

    private String proposedJson(VehicleAllocator.Allocation allocation) {
        try {
            return objectMapper.writeValueAsString(allocation.vehicles().stream()
                    .map(v -> Map.of("label", v.getLabel(), "capacity", String.valueOf(v.getCapacity())))
                    .toList());
        } catch (JsonProcessingException ex) {
            log.error("Erro ao serializar veículos propostos: {}", ex.getMessage());
            return "[]";
        }
    }
}
