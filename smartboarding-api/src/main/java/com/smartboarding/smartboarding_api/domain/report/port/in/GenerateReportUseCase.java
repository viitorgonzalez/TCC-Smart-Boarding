package com.smartboarding.smartboarding_api.domain.report.port.in;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.report.entity.Report;

/// Gera o relatório da lista ou recalcula o existente (mesmo registro) a
/// partir das inscrições ativas.
public interface GenerateReportUseCase {
    Report execute(DailyList dailyList);
}
